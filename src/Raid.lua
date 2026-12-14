-- Blox Fruits | Raid Chip Preparation
-- Selects a Raid type and preferred trade fruit, manages carried/stored fruit,
-- then requests at most one Special Microchip through the archived RaidsNpc flow.

return function(Context)
    local LocalPlayer = Context.LocalPlayer
    local ReplicatedStorage = Context.ReplicatedStorage
    local CommF = Context.CommF
    local State = Context.State
    local Generation = Context.Generation
    local UI = Context.UI
    local Page = UI and UI.RaidPage
    local FruitStorage = Context.FruitStorage

    assert(Page, "RaidPage is unavailable.")
    assert(CommF, "CommF_ is unavailable.")
    assert(type(FruitStorage) == "table", "FruitStorage API is unavailable.")

    local CHIP_RETRY_INTERVAL = 30
    local CHIP_TOOL_WAIT = 8
    local CHIP_PENDING_TIMEOUT = 10
    local ADVANCED_FRUIT_MIN_PRICE = 1000000

    local NormalFallback = {
        "Flame", "Ice", "Quake", "Light", "Dark",
        "Spider", "Magma", "Buddha", "Sand",
    }
    local AdvancedFallback = { "Phoenix", "Dough" }

    local function ReadRaidConfig()
        local Module = ReplicatedStorage:FindFirstChild("Raids")
        if Module then
            local Ok, Result = pcall(require, Module)
            if Ok and type(Result) == "table" then
                local Normal = type(Result.raids) == "table" and Result.raids or NormalFallback
                local Advanced = type(Result.advancedRaids) == "table"
                    and Result.advancedRaids or AdvancedFallback
                return Normal, Advanced
            end
        end
        return NormalFallback, AdvancedFallback
    end

    local NormalRaids, AdvancedRaids = ReadRaidConfig()
    local AdvancedSet = {}
    for _, Name in ipairs(AdvancedRaids) do
        AdvancedSet[Name] = true
    end

    local SelectedRaid = NormalRaids[1] or "Flame"
    local SelectedFruit = nil
    local FruitCatalogue = {}
    local FruitByName = {}
    local FruitCatalogueReady = false
    local FruitCatalogueError = nil

    local AutoLoadFruit = true
    local AllowMaxedTrade = false
    local AutoBuyEnabled = false
    local AutoBuyToken = 0
    local AutoBuyBusy = false
    local AutoBuyNextAt = 0
    local RaidEventState = nil

    local Card
    local RaidButton
    local FruitButton
    local RaidPopup
    local FruitPopup
    local AutoLoadButton
    local MaxedTradeButton
    local AutoBuyButton
    local StatusLabel
    local LastStatus = ""

    local function IsCurrentGeneration()
        return State.Generation == Generation
            and UI.ScreenGui ~= nil
            and UI.ScreenGui.Parent ~= nil
    end

    local function KeepConnection(Connection)
        if type(Context.KeepUIConnection) == "function" then
            Context.KeepUIConnection(Connection)
        end
        return Connection
    end

    local function SetStatus(Message, IsError)
        Message = tostring(Message)
        if StatusLabel and StatusLabel.Parent then
            StatusLabel.Text = Message
            StatusLabel.TextColor3 = IsError
                and Color3.fromRGB(225, 140, 140)
                or UI.Colors.Muted
        end
        if Message ~= LastStatus then
            LastStatus = Message
        end
    end

    local function FormatPrice(Value)
        Value = math.max(0, math.floor(tonumber(Value) or 0))
        local Text = tostring(Value)
        local Formatted = Text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
        if Formatted:sub(1, 1) == "," then
            Formatted = Formatted:sub(2)
        end
        return Formatted
    end

    local function IsAdvancedRaid(Name)
        return AdvancedSet[Name] == true
    end

    local function IsFruitEligibleForRaid(Name)
        local Data = FruitByName[Name]
        local Price = Data and tonumber(Data.Price)
        if not Price then
            return false
        end
        return not IsAdvancedRaid(SelectedRaid) or Price >= ADVANCED_FRUIT_MIN_PRICE
    end

    local function GetFruitOptions()
        local Result = {}
        for _, Entry in ipairs(FruitCatalogue) do
            if IsFruitEligibleForRaid(Entry.Name) then
                Result[#Result + 1] = Entry
            end
        end
        return Result
    end

    local function UpdateRaidButton()
        if RaidButton and RaidButton.Parent then
            RaidButton.Text = tostring(SelectedRaid) .. "  v"
        end
    end

    local function UpdateFruitButton()
        if not FruitButton or not FruitButton.Parent then
            return
        end
        if not FruitCatalogueReady then
            FruitButton.Text = "Loading fruit list..."
        elseif SelectedFruit then
            local Data = FruitByName[SelectedFruit]
            FruitButton.Text = SelectedFruit .. (Data and (" • " .. FormatPrice(Data.Price)) or "") .. "  v"
        else
            FruitButton.Text = "No eligible trade fruit  v"
        end
    end

    local function RefreshFruitSelection()
        local Options = GetFruitOptions()
        local StillValid = false
        for _, Entry in ipairs(Options) do
            if Entry.Name == SelectedFruit then
                StillValid = true
                break
            end
        end

        if not StillValid then
            SelectedFruit = Options[1] and Options[1].Name or nil
        end

        UpdateFruitButton()
    end

    local function ClosePopups()
        if RaidPopup then
            RaidPopup.Visible = false
        end
        if FruitPopup then
            FruitPopup.Visible = false
        end
    end

    local function ClearPopup(Popup)
        for _, Child in ipairs(Popup:GetChildren()) do
            if Child:IsA("TextButton") or Child.Name == "EmptyOptionMessage" then
                Child:Destroy()
            end
        end
    end

    local function CreatePopup(Name, Y)
        local Popup = UI.Create("ScrollingFrame", {
            Name = Name,
            Position = UDim2.fromOffset(12, Y),
            Size = UDim2.new(1, -24, 0, 150),
            BackgroundColor3 = UI.Colors.Background,
            BorderColor3 = UI.Colors.Border,
            BorderSizePixel = 1,
            Visible = false,
            Active = true,
            ClipsDescendants = true,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = UI.Colors.Muted,
            ZIndex = 30,
        }, Card)
        UI.AddCorner(Popup, 5)
        UI.Create("UIPadding", {
            PaddingTop = UDim.new(0, 4),
            PaddingBottom = UDim.new(0, 4),
            PaddingLeft = UDim.new(0, 4),
            PaddingRight = UDim.new(0, 4),
        }, Popup)
        UI.Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 2),
        }, Popup)
        return Popup
    end

    local function PopulatePopup(Popup, Options, SelectedValue, OnSelect, EmptyText)
        ClearPopup(Popup)

        if #Options == 0 then
            local Empty = UI.Create("TextLabel", {
                Name = "EmptyOptionMessage",
                Size = UDim2.new(1, -4, 0, 28),
                BackgroundTransparency = 1,
                Text = EmptyText or "No options available.",
                TextColor3 = UI.Colors.Muted,
                TextSize = 9,
                Font = Enum.Font.Gotham,
                TextWrapped = true,
                ZIndex = 31,
            }, Popup)
            return
        end

        for Index, Option in ipairs(Options) do
            local IsSelected = Option.Name == SelectedValue
            local Button = UI.Create("TextButton", {
                Name = "Option_" .. tostring(Index),
                LayoutOrder = Index,
                Size = UDim2.new(1, -4, 0, 27),
                BackgroundColor3 = IsSelected and UI.Colors.PanelHover or UI.Colors.Panel,
                BorderSizePixel = 0,
                Text = Option.Label or Option.Name,
                TextColor3 = UI.Colors.Text,
                TextSize = 10,
                Font = Enum.Font.GothamMedium,
                AutoButtonColor = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 31,
            }, Popup)
            UI.AddCorner(Button, 4)

            KeepConnection(Button.MouseButton1Click:Connect(function()
                OnSelect(Option)
                ClosePopups()
            end))
        end
    end

    local function GetBackpack()
        return LocalPlayer:FindFirstChildOfClass("Backpack")
            or LocalPlayer:FindFirstChild("Backpack")
    end

    local function GetChipTool()
        local Containers = {}
        if LocalPlayer.Character then
            Containers[#Containers + 1] = LocalPlayer.Character
        end
        local Backpack = GetBackpack()
        if Backpack then
            Containers[#Containers + 1] = Backpack
        end

        for _, Container in ipairs(Containers) do
            for _, Tool in ipairs(Container:GetChildren()) do
                if Tool:IsA("Tool") then
                    local Name = string.lower(Tool.Name)
                    local OriginalName = string.lower(tostring(Tool:GetAttribute("OriginalName") or ""))
                    if Name == "special microchip"
                        or string.find(Name, "microchip", 1, true)
                        or string.find(OriginalName, "microchip", 1, true) then
                        return Tool
                    end
                end
            end
        end
        return nil
    end

    local function IsRaidActive()
        if RaidEventState ~= nil then
            return RaidEventState
        end

        local PlayerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local MainGui = PlayerGui and PlayerGui:FindFirstChild("Main")
        local Timer = MainGui and MainGui:FindFirstChild("Timer")
        return Timer ~= nil and Timer.Visible == true
    end

    local function GetCarriedFruits()
        local Ok, Result = pcall(FruitStorage.GetCarriedFruits)
        if not Ok then
            return nil, tostring(Result)
        end
        if type(Result) ~= "table" then
            return nil, "Carried fruit inventory is unavailable."
        end
        return Result
    end

    local function GetStoredFruitCounts()
        local Ok, Counts, ErrorMessage = pcall(FruitStorage.GetStoredFruitCounts)
        if not Ok then
            return nil, tostring(Counts)
        end
        if type(Counts) ~= "table" then
            return nil, tostring(ErrorMessage or "Stored fruit inventory is unavailable.")
        end
        return Counts
    end

    local function FindCarriedFruit(Name, Carried)
        for _, Entry in ipairs(Carried) do
            if Entry.Name == Name then
                return Entry
            end
        end
        return nil
    end

    local function WaitForFruit(Name, ShouldExist, Timeout)
        local Deadline = os.clock() + Timeout
        repeat
            local Carried = GetCarriedFruits()
            if Carried then
                local Entry = FindCarriedFruit(Name, Carried)
                if (Entry ~= nil) == ShouldExist then
                    return true, Entry
                end
            end
            task.wait(0.15)
        until os.clock() >= Deadline or not IsCurrentGeneration()
        return false
    end

    local function WaitForChip(Timeout)
        local Deadline = os.clock() + Timeout
        repeat
            local Tool = GetChipTool()
            if Tool then
                return Tool
            end
            task.wait(0.15)
        until os.clock() >= Deadline or not IsCurrentGeneration()
        return nil
    end

    local function CheckRaidNpc()
        local Ok, CanEnter, Unlocks = pcall(function()
            return CommF:InvokeServer("RaidsNpc", "Check")
        end)
        if not Ok then
            return false, "Raid NPC check failed: " .. tostring(CanEnter)
        end
        if CanEnter == 0 or CanEnter == false or CanEnter == nil then
            return false, "Raid access is unavailable. Hosting a Raid requires level 1100."
        end
        return true, type(Unlocks) == "table" and Unlocks or {}
    end

    local function CheckAdvancedUnlock(Unlocks)
        if not IsAdvancedRaid(SelectedRaid) then
            return true
        end
        local Unlocked = type(Unlocks) == "table"
            and (Unlocks[SelectedRaid] == true or Unlocks[SelectedRaid] == 1)
        if not Unlocked then
            return false, SelectedRaid .. " Raid is not unlocked for this account."
        end
        return true
    end

    local function StoreUnselectedCarriedFruits()
        local Carried, ReadError = GetCarriedFruits()
        if not Carried then
            return nil, "Cannot read carried fruits: " .. tostring(ReadError)
        end

        for _, Entry in ipairs(Carried) do
            if Entry.Name ~= SelectedFruit then
                SetStatus("Storing unselected fruit " .. tostring(Entry.Name) .. "...")
                local CallOk, Ok, StateName, Detail, StorageKey =
                    pcall(FruitStorage.StoreFruitTool, Entry.Tool)

                if not CallOk then
                    return nil, "StoreFruit call failed: " .. tostring(Ok)
                end

                if Ok and StateName == "stored" then
                    local Removed = WaitForFruit(Entry.Name, false, 3)
                    if not Removed then
                        return nil, "StoreFruit reported success but " .. tostring(Entry.Name)
                            .. " is still in Backpack / Character."
                    end
                elseif StateName == "full" then
                    local PriceData = FruitByName[Entry.Name]
                    local Price = PriceData and tonumber(PriceData.Price) or nil
                    local PriceIsValid = Price ~= nil
                        and (not IsAdvancedRaid(SelectedRaid) or Price >= ADVANCED_FRUIT_MIN_PRICE)

                    if AllowMaxedTrade then
                        if PriceIsValid then
                            SetStatus("Storage is full. Override is trading " .. tostring(Entry.Name)
                                .. " instead of the preferred trade fruit.")
                            return Entry.Name
                        end

                        -- This carried fruit does not meet the Advanced Raid trade threshold.
                        -- Leave it untouched and allow the server's currency option instead.
                        SetStatus("Storage is full and the carried fruit is below the Advanced Raid trade value. Proceeding with currency.")
                        return "__USE_CURRENCY__"
                    end

                    return nil, "Storage is full for " .. tostring(StorageKey or Entry.Name)
                        .. " (capacity " .. tostring(Detail) .. "). "
                        .. "Enable Allow Maxed Trade to continue with the carried fruit or currency."
                else
                    return nil, "Could not store " .. tostring(Entry.Name) .. ": "
                        .. tostring(Detail or StateName)
                end
            end
        end

        return false
    end

    local function PrepareTradeFruit()
        if FruitStorage.StorageReady == false then
            return nil, "Fruit Storage API is unavailable: "
                .. tostring(FruitStorage.StorageError or "Item modules could not be loaded.")
        end

        local OverrideName, StoreError = StoreUnselectedCarriedFruits()
        if OverrideName == nil and StoreError then
            return nil, StoreError
        end
        if OverrideName == "__USE_CURRENCY__" then
            return nil
        end
        if type(OverrideName) == "string" then
            return OverrideName
        end

        local Carried, ReadError = GetCarriedFruits()
        if not Carried then
            return nil, "Cannot re-read carried fruits: " .. tostring(ReadError)
        end

        if SelectedFruit and IsFruitEligibleForRaid(SelectedFruit)
            and FindCarriedFruit(SelectedFruit, Carried) then
            return SelectedFruit
        end

        if not AutoLoadFruit or not SelectedFruit then
            return nil
        end

        local Counts, CountError = GetStoredFruitCounts()
        if not Counts then
            return nil, "Cannot read stored fruit counts: " .. tostring(CountError)
        end

        if (Counts[SelectedFruit] or 0) <= 0 then
            return nil
        end

        SetStatus("Loading " .. SelectedFruit .. " from Fruit Storage...")
        local CallOk, LoadOk, LoadResult =
            pcall(FruitStorage.LoadStoredFruit, SelectedFruit)
        if not CallOk then
            return nil, "LoadFruit call failed: " .. tostring(LoadOk)
        end
        if not LoadOk then
            -- The item replication can arrive slightly after the remote response.
            local Appeared = WaitForFruit(SelectedFruit, true, 2)
            if not Appeared then
                return nil, "LoadFruit failed for " .. SelectedFruit .. ": " .. tostring(LoadResult)
            end
        else
            local Appeared = WaitForFruit(SelectedFruit, true, 4)
            if not Appeared then
                return nil, "LoadFruit was accepted but " .. SelectedFruit .. " did not appear in Backpack."
            end
        end

        return SelectedFruit
    end

    local function PurchaseSelectedChip()
        if GetChipTool() then
            return "complete", "Special Microchip is already in Backpack / Character."
        end

        if IsRaidActive() then
            return "wait", "A Raid is active. Waiting until it finishes before buying another chip."
        end

        local SeaId = Context.Movement
            and type(Context.Movement.GetSeaId) == "function"
            and Context.Movement.GetSeaId()
        if SeaId ~= 2 and SeaId ~= 3 then
            return "stop", "Raid chips can only be prepared in Sea 2 or Sea 3."
        end

        local CheckOk, UnlocksOrError = CheckRaidNpc()
        if not CheckOk then
            return "stop", UnlocksOrError
        end

        local UnlockOk, UnlockError = CheckAdvancedUnlock(UnlocksOrError)
        if not UnlockOk then
            return "stop", UnlockError
        end

        local TradeFruit, PrepareError = PrepareTradeFruit()
        if PrepareError then
            return "stop", PrepareError
        end

        if TradeFruit then
            SetStatus("Preferred trade fruit ready: " .. TradeFruit .. ". Requesting " .. SelectedRaid .. " chip...")
        else
            local Cost = IsAdvancedRaid(SelectedRaid) and "1,000 Fragments" or "100,000 Beli"
            SetStatus("No eligible physical fruit available. Requesting chip using currency (" .. Cost .. ")...")
        end

        local Ok, Result = pcall(function()
            return CommF:InvokeServer("RaidsNpc", "Select", SelectedRaid)
        end)

        if not Ok then
            return "retry", "Chip request failed: " .. tostring(Result)
        end

        if Result == 1 or Result == true then
            local Chip = WaitForChip(CHIP_TOOL_WAIT)
            if Chip then
                return "complete", "Received Special Microchip for " .. SelectedRaid .. "."
            end
            return "pending", "Server accepted the request, but Special Microchip has not appeared yet. No duplicate request will be sent."
        end

        if Result == 0 then
            return "stop", "Server rejected the purchase. Hosting a Raid requires level 1100."
        end

        if type(Result) == "string" then
            local Lower = string.lower(Result)
            if string.find(Lower, "2 hour", 1, true)
                or string.find(Lower, "every 2", 1, true)
                or string.find(Lower, "cooldown", 1, true) then
                return "cooldown", Result
            end
            return "stop", Result
        end

        return "retry", "RaidsNpc Select returned: " .. tostring(Result)
    end

    local function UpdateToggleButton(Button, Enabled, OnText, OffText)
        if not Button or not Button.Parent then
            return
        end
        Button.Text = Enabled and OnText or OffText
        Button.TextColor3 = Enabled and UI.Colors.Text or UI.Colors.Muted
        Button.BackgroundColor3 = Enabled
            and Color3.fromRGB(70, 73, 80)
            or UI.Colors.PanelHover
    end

    local function SetAutoLoadFruit(Enabled)
        AutoLoadFruit = Enabled == true
        UpdateToggleButton(
            AutoLoadButton,
            AutoLoadFruit,
            "Auto Load: ON",
            "Auto Load: OFF"
        )
        if AutoLoadFruit then
            SetStatus("Auto Load enabled. Selected fruit will be loaded from storage when available.")
        else
            SetStatus("Auto Load disabled. If selected fruit is not carried, chip purchase uses currency.")
        end
    end

    local function SetAllowMaxedTrade(Enabled)
        AllowMaxedTrade = Enabled == true
        UpdateToggleButton(
            MaxedTradeButton,
            AllowMaxedTrade,
            "Allow Maxed Trade: ON",
            "Allow Maxed Trade: OFF"
        )
        SetStatus(AllowMaxedTrade
            and "Allow Maxed Trade ON. If storage is full, a valid carried fruit may be traded; an ineligible fruit is left untouched and currency is used."
            or "Allow Maxed Trade OFF. If an unselected carried fruit cannot be stored, Auto Buy stops.")
    end

    local function SetAutoBuy(Enabled, Reason)
        AutoBuyEnabled = Enabled == true
        AutoBuyToken = AutoBuyToken + 1
        State.RaidAutoBuyEnabled = AutoBuyEnabled
        UpdateToggleButton(
            AutoBuyButton,
            AutoBuyEnabled,
            "Auto Buy: ON",
            "Auto Buy: OFF"
        )

        if not AutoBuyEnabled then
            if Reason then
                SetStatus(Reason)
            elseif LastStatus == "" then
                SetStatus("Auto Buy is OFF.")
            end
            return
        end

        if GetChipTool() then
            SetAutoBuy(false, "One Special Microchip is already in Backpack / Character.")
            return
        end

        if not FruitCatalogueReady then
            SetAutoBuy(false, "Fruit catalogue is not ready: " .. tostring(FruitCatalogueError or "loading"))
            return
        end

        AutoBuyNextAt = 0
        local Token = AutoBuyToken
        SetStatus("Auto Buy ON. Preparing one Special Microchip...")

        task.spawn(function()
            while AutoBuyEnabled
                and AutoBuyToken == Token
                and IsCurrentGeneration() do

                if GetChipTool() then
                    SetAutoBuy(false, "One Special Microchip received. Auto Buy stopped.")
                    break
                end

                if os.clock() >= AutoBuyNextAt and not AutoBuyBusy then
                    AutoBuyBusy = true
                    local StateName, Message = "retry", "Unknown purchase state."
                    local Ok, ResultState, ResultMessage = pcall(PurchaseSelectedChip)
                    if Ok then
                        StateName = ResultState
                        Message = ResultMessage
                    else
                        Message = "Raid chip preparation failed: " .. tostring(ResultState)
                    end
                    AutoBuyBusy = false
                    if not AutoBuyEnabled or AutoBuyToken ~= Token or not IsCurrentGeneration() then
                        break
                    end

                    if StateName == "complete" then
                        SetAutoBuy(false, Message)
                        break
                    elseif StateName == "stop" then
                        SetAutoBuy(false, Message)
                        break
                    elseif StateName == "wait" then
                        SetStatus(Message)
                        AutoBuyNextAt = os.clock() + 1
                    elseif StateName == "pending" then
                        SetStatus(Message)
                        task.wait(CHIP_PENDING_TIMEOUT)
                        if GetChipTool() then
                            SetAutoBuy(false, "One Special Microchip received. Auto Buy stopped.")
                        else
                            SetAutoBuy(false, "No chip appeared after an accepted request. Auto Buy stopped to prevent a duplicate purchase.")
                        end
                        break
                    elseif StateName == "cooldown" then
                        SetStatus("Server cooldown: " .. tostring(Message), true)
                        local Lower = string.lower(tostring(Message))
                        local Cooldown = (string.find(Lower, "2 hour", 1, true)
                            or string.find(Lower, "every 2", 1, true))
                            and 2 * 60 * 60 or 60
                        AutoBuyNextAt = os.clock() + Cooldown
                    else
                        SetStatus(Message, true)
                        AutoBuyNextAt = os.clock() + CHIP_RETRY_INTERVAL
                    end
                end

                task.wait(0.2)
            end
        end)
    end

    local function StopRaidPreparation()
        SetAutoBuy(false, "Raid chip preparation stopped for reload.")
        State.RaidAutoBuyEnabled = false
    end

    -- UI ---------------------------------------------------------------------
    Card = UI.Create("Frame", {
        Name = "RaidChipPreparationCard",
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 465),
        BackgroundColor3 = UI.Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    UI.AddCorner(Card, 6)
    UI.AddStroke(Card, UI.Colors.Border, 0.35)

    UI.Create("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -24, 0, 20),
        BackgroundTransparency = 1,
        Text = "RAID CHIP PREPARATION",
        TextColor3 = UI.Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    UI.Create("TextLabel", {
        Position = UDim2.fromOffset(12, 31),
        Size = UDim2.new(1, -24, 0, 15),
        BackgroundTransparency = 1,
        Text = "Raid type",
        TextColor3 = UI.Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    RaidButton = UI.Create("TextButton", {
        Name = "RaidTypeDropdown",
        Position = UDim2.fromOffset(12, 48),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = tostring(SelectedRaid) .. "  v",
        TextColor3 = UI.Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)
    UI.AddCorner(RaidButton, 5)
    UI.AddStroke(RaidButton, UI.Colors.Border, 0.3)

    UI.Create("TextLabel", {
        Position = UDim2.fromOffset(12, 88),
        Size = UDim2.new(1, -24, 0, 15),
        BackgroundTransparency = 1,
        Text = "Preferred trade fruit",
        TextColor3 = UI.Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    FruitButton = UI.Create("TextButton", {
        Name = "TradeFruitDropdown",
        Position = UDim2.fromOffset(12, 105),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Loading fruit list...",
        TextColor3 = UI.Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)
    UI.AddCorner(FruitButton, 5)
    UI.AddStroke(FruitButton, UI.Colors.Border, 0.3)

    RaidPopup = CreatePopup("RaidTypeOptions", 82)
    FruitPopup = CreatePopup("TradeFruitOptions", 140)

    MaxedTradeButton = UI.Create("TextButton", {
        Name = "AllowMaxedFruitTrade",
        Position = UDim2.fromOffset(12, 294),
        Size = UDim2.new(1, -24, 0, 32),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Allow Maxed Trade: OFF",
        TextColor3 = UI.Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    UI.AddCorner(MaxedTradeButton, 5)
    UI.AddStroke(MaxedTradeButton, UI.Colors.Border, 0.3)

    UI.Create("TextLabel", {
        Position = UDim2.fromOffset(12, 328),
        Size = UDim2.new(1, -24, 0, 24),
        BackgroundTransparency = 1,
        Text = "When storage is full, ON allows a valid carried fruit to be traded or uses currency if that fruit is not eligible.",
        TextColor3 = UI.Colors.Muted,
        TextSize = 8,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    AutoLoadButton = UI.Create("TextButton", {
        Name = "AutoLoadTradeFruit",
        Position = UDim2.fromOffset(12, 355),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Auto Load: ON",
        TextColor3 = UI.Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    UI.AddCorner(AutoLoadButton, 5)
    UI.AddStroke(AutoLoadButton, UI.Colors.Border, 0.3)

    AutoBuyButton = UI.Create("TextButton", {
        Name = "AutoBuyOneChip",
        Position = UDim2.fromOffset(12, 390),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Auto Buy: OFF",
        TextColor3 = UI.Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    UI.AddCorner(AutoBuyButton, 5)
    UI.AddStroke(AutoBuyButton, UI.Colors.Border, 0.3)

    StatusLabel = UI.Create("TextLabel", {
        Name = "RaidChipStatus",
        Position = UDim2.fromOffset(12, 425),
        Size = UDim2.new(1, -24, 0, 32),
        BackgroundTransparency = 1,
        Text = "Idle. Select Raid and trade fruit, then enable Auto Buy.",
        TextColor3 = UI.Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, Card)

    local function RefreshRaidPopup()
        local Options = {}
        for _, Name in ipairs(NormalRaids) do
            Options[#Options + 1] = {
                Name = Name,
                Label = Name .. " Raid",
            }
        end
        for _, Name in ipairs(AdvancedRaids) do
            Options[#Options + 1] = {
                Name = Name,
                Label = "Advanced • " .. Name,
            }
        end

        PopulatePopup(RaidPopup, Options, SelectedRaid, function(Option)
            if AutoBuyEnabled then
                SetAutoBuy(false, "Auto Buy stopped because the Raid type changed.")
            end
            SelectedRaid = Option.Name
            UpdateRaidButton()
            RefreshFruitSelection()
            SetStatus("Selected " .. SelectedRaid .. " Raid.")
        end, "No Raid types available.")
    end

    local function RefreshFruitPopup()
        local Options = {}
        for _, Entry in ipairs(GetFruitOptions()) do
            Options[#Options + 1] = {
                Name = Entry.Name,
                Label = Entry.Name .. " • " .. FormatPrice(Entry.Price),
            }
        end

        PopulatePopup(FruitPopup, Options, SelectedFruit, function(Option)
            if AutoBuyEnabled then
                SetAutoBuy(false, "Auto Buy stopped because the trade fruit changed.")
            end
            SelectedFruit = Option.Name
            UpdateFruitButton()
            SetStatus("Preferred trade fruit: " .. SelectedFruit .. ".")
        end, FruitCatalogueError or (IsAdvancedRaid(SelectedRaid)
            and "No fruit worth at least 1,000,000 is listed."
            or "Fruit catalogue is empty.")
        )
    end

    KeepConnection(RaidButton.MouseButton1Click:Connect(function()
        if not FruitCatalogueReady and not RaidPopup.Visible then
            SetStatus("Loading Raid options and fruit catalogue...")
        end
        RaidPopup.Visible = not RaidPopup.Visible
        FruitPopup.Visible = false
        RefreshRaidPopup()
    end))

    KeepConnection(FruitButton.MouseButton1Click:Connect(function()
        if not FruitCatalogueReady then
            SetStatus("Fruit catalogue is not ready: " .. tostring(FruitCatalogueError or "loading"))
            return
        end
        FruitPopup.Visible = not FruitPopup.Visible
        RaidPopup.Visible = false
        RefreshFruitPopup()
    end))

    KeepConnection(MaxedTradeButton.MouseButton1Click:Connect(function()
        SetAllowMaxedTrade(not AllowMaxedTrade)
    end))

    KeepConnection(AutoLoadButton.MouseButton1Click:Connect(function()
        SetAutoLoadFruit(not AutoLoadFruit)
    end))

    KeepConnection(AutoBuyButton.MouseButton1Click:Connect(function()
        SetAutoBuy(not AutoBuyEnabled)
    end))

    -- Raid event state prevents chip purchases during an active session.
    local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local RaidRemote = Remotes and Remotes:FindFirstChild("Raids")
    if RaidRemote and RaidRemote:IsA("RemoteEvent") then
        KeepConnection(RaidRemote.OnClientEvent:Connect(function(Kind)
            if not IsCurrentGeneration() then
                return
            end
            if Kind == "StartTimer" then
                RaidEventState = true
                if AutoBuyEnabled then
                    SetStatus("Raid started. Auto Buy is paused until the Raid finishes.")
                end
            elseif Kind == "Finished" then
                RaidEventState = false
                if AutoBuyEnabled then
                    SetStatus("Raid finished. Auto Buy can prepare the next chip.")
                end
            end
        end))
    end

    -- Stop at once when one Special Microchip enters either inventory container.
    local function WatchForChip(Container)
        if not Container then
            return
        end
        KeepConnection(Container.ChildAdded:Connect(function(Child)
            if AutoBuyEnabled and Child:IsA("Tool") then
                task.defer(function()
                    if AutoBuyEnabled and GetChipTool() then
                        SetAutoBuy(false, "One Special Microchip received. Auto Buy stopped.")
                    end
                end)
            end
        end))
    end

    WatchForChip(GetBackpack())
    WatchForChip(LocalPlayer.Character)
    KeepConnection(LocalPlayer.ChildAdded:Connect(function(Child)
        if Child:IsA("Backpack") then
            WatchForChip(Child)
        end
    end))
    KeepConnection(LocalPlayer.CharacterAdded:Connect(WatchForChip))

    State.StopRaid = StopRaidPreparation
    State.RaidAutoBuyEnabled = false

    UpdateRaidButton()
    UpdateFruitButton()
    UpdateToggleButton(AutoLoadButton, AutoLoadFruit, "Auto Load: ON", "Auto Load: OFF")
    UpdateToggleButton(MaxedTradeButton, AllowMaxedTrade, "Maxed Trade: ON", "Maxed Trade: OFF")
    UpdateToggleButton(AutoBuyButton, AutoBuyEnabled, "Auto Buy: ON", "Auto Buy: OFF")
    RefreshRaidPopup()
    RefreshFruitPopup()

    -- GetFruits provides the server's real StorageKey/price catalogue used by LoadFruit.
    task.spawn(function()
        local Ok, Result = pcall(function()
            return CommF:InvokeServer("GetFruits")
        end)

        if not IsCurrentGeneration() then
            return
        end

        if not Ok or type(Result) ~= "table" then
            FruitCatalogueError = "GetFruits failed: " .. tostring(Result)
            FruitCatalogueReady = false
            UpdateFruitButton()
            SetStatus(FruitCatalogueError, true)
            return
        end

        local ByName = {}
        for _, Entry in pairs(Result) do
            if type(Entry) == "table" then
                local Name = Entry.Name
                local Price = tonumber(Entry.Price)
                if type(Name) == "string" and Name ~= "" and Price and Price > 0 then
                    ByName[Name] = {
                        Name = Name,
                        Price = Price,
                    }
                end
            end
        end

        FruitCatalogue = {}
        for _, Entry in pairs(ByName) do
            FruitCatalogue[#FruitCatalogue + 1] = Entry
        end
        table.sort(FruitCatalogue, function(A, B)
            if A.Price == B.Price then
                return A.Name < B.Name
            end
            return A.Price < B.Price
        end)

        FruitByName = ByName
        FruitCatalogueReady = #FruitCatalogue > 0
        FruitCatalogueError = FruitCatalogueReady and nil or "GetFruits returned no priced fruit entries."

        RefreshFruitSelection()
        UpdateFruitButton()
        RefreshFruitPopup()

        SetStatus(FruitCatalogueReady
            and ("Loaded " .. tostring(#FruitCatalogue) .. " physical fruit entries.")
            or tostring(FruitCatalogueError), not FruitCatalogueReady)
    end)

    return {
        SetAutoBuy = SetAutoBuy,
        SetAutoLoadFruit = SetAutoLoadFruit,
        SetAllowMaxedTrade = SetAllowMaxedTrade,
        GetSelectedRaid = function() return SelectedRaid end,
        GetSelectedFruit = function() return SelectedFruit end,
        Stop = StopRaidPreparation,
    }
end
