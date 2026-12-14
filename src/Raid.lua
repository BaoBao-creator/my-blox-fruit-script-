-- Blox Fruits | Normal Raid Chip Preparation
-- Automatically prepares Normal Raid chips only. Advanced Raid chips are manual-only.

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
    local BELI_COOLDOWN_POLL = 10

    local NormalFallback = {
        "Flame", "Ice", "Quake", "Light", "Dark",
        "Spider", "Magma", "Buddha", "Sand",
    }
    local UnsupportedRaidFallback = { "Phoenix", "Dough" }

    local function ReadNormalRaidConfig()
        local Module = ReplicatedStorage:FindFirstChild("Raids")
        if Module then
            local Ok, Result = pcall(require, Module)
            if Ok and type(Result) == "table" then
                local Unsupported = {}
                local UnsupportedList = type(Result.advancedRaids) == "table"
                    and Result.advancedRaids or UnsupportedRaidFallback
                for _, Name in ipairs(UnsupportedList) do
                    Unsupported[Name] = true
                end

                local Source = type(Result.raids) == "table"
                    and Result.raids or NormalFallback
                local Normal = {}
                for _, Name in ipairs(Source) do
                    if type(Name) == "string" and Name ~= "" and not Unsupported[Name] then
                        Normal[#Normal + 1] = Name
                    end
                end
                if #Normal > 0 then
                    return Normal
                end
            end
        end
        return NormalFallback
    end

    local NormalRaids = ReadNormalRaidConfig()
    local NormalRaidSet = {}
    for _, Name in ipairs(NormalRaids) do
        NormalRaidSet[Name] = true
    end

    local SavedRaidSettings = type(Context.Config) == "table"
        and type(Context.Config.RaidSettings) == "table"
        and Context.Config.RaidSettings or {}
    local SavedFruitList = type(SavedRaidSettings.SelectedFruits) == "table"
        and SavedRaidSettings.SelectedFruits or {}

    local SelectedRaid = NormalRaidSet[SavedRaidSettings.SelectedRaid]
        and SavedRaidSettings.SelectedRaid or NormalRaids[1] or "Flame"
    local SelectedFruits = {}
    local SelectedFruitOrder = {}
    for _, Name in ipairs(SavedFruitList) do
        if type(Name) == "string" and Name ~= "" and not SelectedFruits[Name] then
            SelectedFruits[Name] = true
            SelectedFruitOrder[#SelectedFruitOrder + 1] = Name
        end
    end
    local FruitSelectionInitialized = SavedRaidSettings.FruitSelectionInitialized == true
    local FruitCatalogue = {}
    local FruitByName = {}
    local FruitCatalogueReady = false
    local FruitCatalogueError = nil

    local AutoLoadFruit = true
    if type(SavedRaidSettings.AutoLoadFruit) == "boolean" then
        AutoLoadFruit = SavedRaidSettings.AutoLoadFruit
    end
    local AllowMaxedTrade = SavedRaidSettings.AllowMaxedTrade == true
    local AutoBuyEnabled = SavedRaidSettings.AutoBuyEnabled == true
    local AutoBuyToken = 0
    local AutoBuyBusy = false
    local AutoBuyNextAt = 0
    local BeliCooldownUntil = math.max(0, math.floor(tonumber(SavedRaidSettings.BeliCooldownUntil) or 0))
    local PurchasePending = false
    local PendingPurchaseUsesBeli = false
    local PendingFruitLoadName = nil
    local AutoBuyPauseReason = nil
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

    local function IsFruitEligibleForRaid(Name)
        local Data = FruitByName[Name]
        local Price = Data and tonumber(Data.Price)
        return Price ~= nil and Price > 0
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

    local function GetSelectedFruitCount()
        return #SelectedFruitOrder
    end

    local function IsFruitSelected(Name)
        return SelectedFruits[Name] == true
    end

    local function GetSelectedFruitNames()
        local Result = {}
        for _, Name in ipairs(SelectedFruitOrder) do
            if IsFruitSelected(Name) and FruitByName[Name] then
                Result[#Result + 1] = Name
            end
        end
        return Result
    end

    local function SaveRaidSettings()
        if type(Context.Config) ~= "table" then
            return false
        end

        local SavedFruits = {}
        for _, Name in ipairs(SelectedFruitOrder) do
            if IsFruitSelected(Name) then
                SavedFruits[#SavedFruits + 1] = Name
            end
        end

        Context.Config.RaidSettings = {
            SelectedRaid = SelectedRaid,
            SelectedFruits = SavedFruits,
            FruitSelectionInitialized = FruitSelectionInitialized,
            AutoLoadFruit = AutoLoadFruit,
            AllowMaxedTrade = AllowMaxedTrade,
            AutoBuyEnabled = AutoBuyEnabled,
            BeliCooldownUntil = BeliCooldownUntil,
        }

        if type(Context.SaveSettings) == "function" then
            return Context.SaveSettings()
        end
        return false
    end

    local function UpdateFruitButton()
        if not FruitButton or not FruitButton.Parent then
            return
        end
        if not FruitCatalogueReady then
            FruitButton.Text = "Loading fruit list..."
            return
        end

        local Count = GetSelectedFruitCount()
        if Count == 0 then
            FruitButton.Text = "No trade fruits selected  v"
        elseif Count == 1 then
            local Name = SelectedFruitOrder[1]
            local Data = FruitByName[Name]
            FruitButton.Text = Name .. (Data and (" • " .. FormatPrice(Data.Price)) or "") .. "  v"
        else
            FruitButton.Text = tostring(Count) .. " trade fruits selected  v"
        end
    end

    local function RefreshFruitSelection()
        local Valid = {}
        local ValidOrder = {}
        for _, Name in ipairs(SelectedFruitOrder) do
            if SelectedFruits[Name] and FruitByName[Name] and not Valid[Name] then
                Valid[Name] = true
                ValidOrder[#ValidOrder + 1] = Name
            end
        end

        SelectedFruits = Valid
        SelectedFruitOrder = ValidOrder

        if not FruitSelectionInitialized then
            local Options = GetFruitOptions()
            if #Options > 0 then
                SelectedFruits[Options[1].Name] = true
                SelectedFruitOrder[1] = Options[1].Name
            end
            FruitSelectionInitialized = true
        end

        UpdateFruitButton()
        SaveRaidSettings()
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

    local function PopulatePopup(Popup, Options, SelectedValue, OnSelect, EmptyText, KeepOpen)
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
            local IsSelected
            local Label = Option.Label or Option.Name
            if type(SelectedValue) == "table" then
                IsSelected = SelectedValue[Option.Name] == true
                Label = (IsSelected and "[x] " or "[ ] ") .. Label
            else
                IsSelected = Option.Name == SelectedValue
            end

            local Button = UI.Create("TextButton", {
                Name = "Option_" .. tostring(Index),
                LayoutOrder = Index,
                Size = UDim2.new(1, -4, 0, 27),
                BackgroundColor3 = IsSelected and UI.Colors.PanelHover or UI.Colors.Panel,
                BorderSizePixel = 0,
                Text = Label,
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
                if not KeepOpen then
                    ClosePopups()
                end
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
        local Ok, CanEnter = pcall(function()
            return CommF:InvokeServer("RaidsNpc", "Check")
        end)
        if not Ok then
            return false, "Raid NPC check failed: " .. tostring(CanEnter)
        end
        if CanEnter == 0 or CanEnter == false or CanEnter == nil then
            return false, "Raid access is unavailable. Hosting a Raid requires level 1100."
        end
        return true
    end

    local function StoreUnselectedCarriedFruits()
        local Carried, ReadError = GetCarriedFruits()
        if not Carried then
            return nil, "Cannot read carried fruits: " .. tostring(ReadError)
        end

        for _, Entry in ipairs(Carried) do
            if not IsFruitSelected(Entry.Name) then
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

                    if AllowMaxedTrade then
                        if Price and Price > 0 then
                            SetStatus("Storage is full. Override is trading " .. tostring(Entry.Name)
                                .. " instead of the selected trade fruit.")
                            return Entry.Name
                        end

                        -- Unknown/unpriced fruit is left untouched; let the server use currency.
                        SetStatus("Storage is full and this fruit is not in the trade catalogue. Proceeding with currency.")
                        return "__USE_CURRENCY__"
                    end

                    SetStatus("Storage is full for " .. tostring(StorageKey or Entry.Name)
                        .. ". Keeping that fruit and using the Beli purchase path.")
                    return "__USE_CURRENCY__"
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

        local SelectedNames = GetSelectedFruitNames()
        local Carried, ReadError = GetCarriedFruits()
        if not Carried then
            return nil, "Cannot read carried fruits: " .. tostring(ReadError)
        end

        if PendingFruitLoadName then
            local PendingName = PendingFruitLoadName
            if not IsFruitSelected(PendingName) then
                PendingFruitLoadName = nil
            else
                if FindCarriedFruit(PendingName, Carried) then
                    PendingFruitLoadName = nil
                    return PendingName
                end
                return nil, "LoadFruit was accepted for " .. PendingName
                    .. "; waiting for its Tool to replicate before continuing."
            end
        end

        -- A selected fruit already in Backpack / Character is always preferred.
        for _, Name in ipairs(SelectedNames) do
            if FindCarriedFruit(Name, Carried) then
                return Name
            end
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

        Carried, ReadError = GetCarriedFruits()
        if not Carried then
            return nil, "Cannot re-read carried fruits: " .. tostring(ReadError)
        end
        for _, Name in ipairs(SelectedNames) do
            if FindCarriedFruit(Name, Carried) then
                return Name
            end
        end

        if not AutoLoadFruit or #SelectedNames == 0 then
            return nil
        end

        local Counts, CountError = GetStoredFruitCounts()
        if not Counts then
            return nil, "Cannot read stored fruit counts: " .. tostring(CountError)
        end

        -- Try selected stored fruits in the user's selection order, loading only one.
        for _, Name in ipairs(SelectedNames) do
            if (Counts[Name] or 0) > 0 then
                SetStatus("Loading " .. Name .. " from Fruit Storage...")
                local CallOk, LoadOk, LoadResult =
                    pcall(FruitStorage.LoadStoredFruit, Name)
                if not CallOk then
                    return nil, "LoadFruit call failed for " .. Name .. ": " .. tostring(LoadOk)
                end

                if LoadOk then
                    local Appeared = WaitForFruit(Name, true, 4)
                    if Appeared then
                        return Name
                    end
                    PendingFruitLoadName = Name
                    return nil, "LoadFruit was accepted for " .. Name
                        .. " but its Tool has not appeared yet. Waiting instead of sending another load request."
                end

                local Appeared = WaitForFruit(Name, true, 2)
                if Appeared then
                    return Name
                end

                SetStatus("Could not load " .. Name .. "; trying the next selected fruit.", true)
                task.wait(0.2)
            end
        end

        return nil
    end

    local function PurchaseSelectedChip()
        if GetChipTool() then
            return "complete", "Special Microchip is already in Backpack / Character."
        end

        if IsRaidActive() then
            return "wait", "A Raid is active. Waiting until it finishes before buying another chip."
        end

        if not NormalRaidSet[SelectedRaid] then
            return "stop", "Auto Buy supports Normal Raid chips only. Advanced chips must be purchased manually in-game."
        end

        local SeaId = Context.Movement
            and type(Context.Movement.GetSeaId) == "function"
            and Context.Movement.GetSeaId()
        if SeaId ~= 2 and SeaId ~= 3 then
            return "wait", "Auto Buy is waiting for Sea 2 or Sea 3."
        end

        local CheckOk, CheckError = CheckRaidNpc()
        if not CheckOk then
            return "retry", CheckError
        end

        local TradeFruit, PrepareError = PrepareTradeFruit()
        if PrepareError then
            if string.find(PrepareError, "LoadFruit was accepted", 1, true) then
                return "wait", PrepareError
            end
            return "retry", PrepareError
        end

        local UsingBeli = TradeFruit == nil
        if UsingBeli then
            local Remaining = BeliCooldownUntil - os.time()
            if Remaining > 0 then
                return "cooldown",
                    "Beli purchase is on cooldown. Next currency attempt in about "
                        .. tostring(math.ceil(Remaining / 60)) .. " minute(s).",
                    Remaining
            end
            SetStatus("No selected physical fruit available. Requesting Normal chip using 100,000 Beli...")
        else
            SetStatus("Preferred trade fruit ready: " .. TradeFruit .. ". Requesting " .. SelectedRaid .. " chip...")
        end

        local Ok, Result = pcall(function()
            return CommF:InvokeServer("RaidsNpc", "Select", SelectedRaid)
        end)

        if not Ok then
            return "retry", "Chip request failed: " .. tostring(Result)
        end

        if Result == 1 or Result == true then
            if UsingBeli then
                BeliCooldownUntil = os.time() + (2 * 60 * 60)
                SaveRaidSettings()
            end
            PendingPurchaseUsesBeli = UsingBeli
            local Chip = WaitForChip(CHIP_TOOL_WAIT)
            if Chip then
                PendingPurchaseUsesBeli = false
                return "complete", "Received Special Microchip for " .. SelectedRaid .. ". Auto Buy remains ON."
            end
            return "pending", "Server accepted the request, but Special Microchip has not appeared yet. Waiting to avoid a duplicate purchase."
        end

        if Result == 0 then
            return "retry", "Server rejected the purchase. Check Raid access and the 100,000 Beli balance."
        end

        if type(Result) == "string" then
            local Lower = string.lower(Result)
            local IsCooldown = string.find(Lower, "2 hour", 1, true)
                or string.find(Lower, "two hour", 1, true)
                or string.find(Lower, "every 2", 1, true)
                or string.find(Lower, "once every two", 1, true)
                or string.find(Lower, "120 minute", 1, true)
                or string.find(Lower, "2h", 1, true)
                or string.find(Lower, "2 h", 1, true)
                or string.find(Lower, "cooldown", 1, true)

            if IsCooldown then
                if UsingBeli then
                    BeliCooldownUntil = os.time() + (2 * 60 * 60)
                    SaveRaidSettings()
                    return "cooldown", Result, 2 * 60 * 60
                end
                return "retry", "Server temporarily rejected the fruit trade: " .. Result
            end
            return "retry", Result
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
        SaveRaidSettings()
        UpdateToggleButton(
            AutoLoadButton,
            AutoLoadFruit,
            "Auto Load: ON",
            "Auto Load: OFF"
        )
        if AutoLoadFruit then
            SetStatus("Auto Load enabled. Selected fruit will be loaded from storage when available.")
        else
            SetStatus("Auto Load disabled. If selected fruit is not carried, Normal chip purchase uses currency.")
        end
    end

    local function SetAllowMaxedTrade(Enabled)
        AllowMaxedTrade = Enabled == true
        SaveRaidSettings()
        UpdateToggleButton(
            MaxedTradeButton,
            AllowMaxedTrade,
            "Allow Maxed Trade: ON",
            "Allow Maxed Trade: OFF"
        )
        SetStatus(AllowMaxedTrade
            and "Allow Maxed Trade ON. If storage is full, another listed physical fruit may be traded instead."
            or "Allow Maxed Trade OFF. If storage is full, keep unselected fruit and use Beli instead.")
    end

    local function SetAutoBuy(Enabled, Reason, SavePreference)
        AutoBuyEnabled = Enabled == true
        AutoBuyToken = AutoBuyToken + 1
        State.RaidAutoBuyEnabled = AutoBuyEnabled

        if SavePreference ~= false then
            SaveRaidSettings()
        end

        UpdateToggleButton(
            AutoBuyButton,
            AutoBuyEnabled,
            "Auto Buy: ON",
            "Auto Buy: OFF"
        )

        if not AutoBuyEnabled then
            PurchasePending = false
            PendingPurchaseUsesBeli = false
            PendingFruitLoadName = nil
            AutoBuyPauseReason = nil
            if Reason then
                SetStatus(Reason)
            elseif LastStatus == "" then
                SetStatus("Auto Buy is OFF.")
            end
            return
        end

        AutoBuyNextAt = 0
        local Token = AutoBuyToken
        SetStatus(Reason or "Auto Buy ON. It will buy only while no Special Microchip is held.")

        task.spawn(function()
            while AutoBuyEnabled
                and AutoBuyToken == Token
                and IsCurrentGeneration() do

                if GetChipTool() then
                    PurchasePending = false
                    PendingPurchaseUsesBeli = false
                    if AutoBuyPauseReason ~= "chip" then
                        SetStatus("Special Microchip is in Backpack / Character. Auto Buy stays ON and waits until it is used.")
                    end
                    AutoBuyPauseReason = "chip"
                    AutoBuyNextAt = os.clock() + 1

                elseif PurchasePending then
                    if PendingPurchaseUsesBeli
                        and BeliCooldownUntil > 0
                        and os.time() >= BeliCooldownUntil then
                        PurchasePending = false
                        PendingPurchaseUsesBeli = false
                        AutoBuyPauseReason = nil
                        AutoBuyNextAt = 0
                        SetStatus("Beli cooldown expired and no chip appeared. Auto Buy is retrying.")
                    else
                        if AutoBuyPauseReason ~= "pending" then
                            SetStatus("A purchase was accepted but its chip is not visible yet. Waiting to avoid duplicate purchases.")
                        end
                        AutoBuyPauseReason = "pending"
                    end

                elseif not FruitCatalogueReady then
                    if AutoBuyPauseReason ~= "catalogue" then
                        SetStatus("Auto Buy is ON and waiting for the fruit catalogue: "
                            .. tostring(FruitCatalogueError or "loading") .. ".")
                    end
                    AutoBuyPauseReason = "catalogue"

                elseif os.clock() >= AutoBuyNextAt and not AutoBuyBusy then
                    AutoBuyPauseReason = nil
                    AutoBuyBusy = true
                    local StateName, Message, RetrySeconds = "retry", "Unknown purchase state.", nil
                    local Ok, ResultState, ResultMessage, ResultRetrySeconds = pcall(PurchaseSelectedChip)
                    if Ok then
                        StateName = ResultState
                        Message = ResultMessage
                        RetrySeconds = ResultRetrySeconds
                    else
                        Message = "Raid chip preparation failed: " .. tostring(ResultState)
                    end
                    AutoBuyBusy = false
                    if not AutoBuyEnabled or AutoBuyToken ~= Token or not IsCurrentGeneration() then
                        break
                    end

                    if StateName == "complete" then
                        SetStatus(Message)
                        AutoBuyNextAt = os.clock() + 1
                    elseif StateName == "stop" then
                        SetAutoBuy(false, Message)
                        break
                    elseif StateName == "wait" then
                        SetStatus(Message)
                        AutoBuyNextAt = os.clock() + 1
                    elseif StateName == "pending" then
                        PurchasePending = true
                        SetStatus(Message)
                        AutoBuyNextAt = os.clock() + 1
                    elseif StateName == "cooldown" then
                        SetStatus(Message, true)
                        -- Recheck periodically so a newly available selected fruit can bypass the Beli timer.
                        AutoBuyNextAt = os.clock() + math.min(
                            BELI_COOLDOWN_POLL,
                            math.max(1, tonumber(RetrySeconds) or (2 * 60 * 60))
                        )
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
        -- Loader teardown pauses the worker but must not overwrite the saved ON preference.
        AutoBuyEnabled = false
        AutoBuyToken = AutoBuyToken + 1
        State.RaidAutoBuyEnabled = false
        PurchasePending = false
        PendingPurchaseUsesBeli = false
        PendingFruitLoadName = nil
        AutoBuyPauseReason = nil
        UpdateToggleButton(AutoBuyButton, false, "Auto Buy: ON", "Auto Buy: OFF")
        SetStatus("Raid chip preparation paused for reload. Saved Auto Buy preference is preserved.")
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
        Text = "NORMAL RAID CHIP PREPARATION",
        TextColor3 = UI.Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    UI.Create("TextLabel", {
        Position = UDim2.fromOffset(12, 31),
        Size = UDim2.new(1, -24, 0, 15),
        BackgroundTransparency = 1,
        Text = "Normal Raid type",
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
        Text = "When storage is full, ON allows another listed physical fruit to be traded instead of the selected fruit.",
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
        Text = "Idle. Select a Normal Raid and trade fruit, then enable Auto Buy. Advanced chip purchases are manual-only.",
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
        PopulatePopup(RaidPopup, Options, SelectedRaid, function(Option)
            SelectedRaid = Option.Name
            UpdateRaidButton()
            SaveRaidSettings()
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

        PopulatePopup(FruitPopup, Options, SelectedFruits, function(Option)
            local Name = Option.Name
            if SelectedFruits[Name] then
                SelectedFruits[Name] = nil
                for Index, SelectedName in ipairs(SelectedFruitOrder) do
                    if SelectedName == Name then
                        table.remove(SelectedFruitOrder, Index)
                        break
                    end
                end
            else
                SelectedFruits[Name] = true
                SelectedFruitOrder[#SelectedFruitOrder + 1] = Name
            end

            UpdateFruitButton()
            SaveRaidSettings()
            SetStatus(tostring(GetSelectedFruitCount()) .. " trade fruit(s) selected.")
            RefreshFruitPopup()
        end, FruitCatalogueError or "Fruit catalogue is empty.", true)

        if #Options == 0 then
            return
        end

        local function AddAction(Name, Text, Order, Callback)
            local Button = UI.Create("TextButton", {
                Name = Name,
                LayoutOrder = Order,
                Size = UDim2.new(1, -4, 0, 25),
                BackgroundColor3 = UI.Colors.PanelHover,
                BorderSizePixel = 0,
                Text = Text,
                TextColor3 = UI.Colors.Text,
                TextSize = 9,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
                ZIndex = 31,
            }, FruitPopup)
            UI.AddCorner(Button, 4)
            KeepConnection(Button.MouseButton1Click:Connect(Callback))
        end

        AddAction("FruitSelectAll", "Select all", -3, function()
            SelectedFruits = {}
            SelectedFruitOrder = {}
            for _, Option in ipairs(Options) do
                SelectedFruits[Option.Name] = true
                SelectedFruitOrder[#SelectedFruitOrder + 1] = Option.Name
            end
            UpdateFruitButton()
            SaveRaidSettings()
            SetStatus("All " .. tostring(#SelectedFruitOrder) .. " listed fruits selected.")
            RefreshFruitPopup()
        end)

        AddAction("FruitClearAll", "Clear selection", -2, function()
            SelectedFruits = {}
            SelectedFruitOrder = {}
            UpdateFruitButton()
            SaveRaidSettings()
            SetStatus("Trade fruit selection cleared. Auto Buy will use Beli unless a maxed-trade override applies.")
            RefreshFruitPopup()
        end)

        AddAction("FruitDone", "Done", -1, function()
            FruitPopup.Visible = false
        end)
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
                        SetStatus("Special Microchip received. Auto Buy remains ON and waits until it is used.")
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
    State.RaidAutoBuyEnabled = AutoBuyEnabled

    UpdateRaidButton()
    UpdateFruitButton()
    UpdateToggleButton(AutoLoadButton, AutoLoadFruit, "Auto Load: ON", "Auto Load: OFF")
    UpdateToggleButton(MaxedTradeButton, AllowMaxedTrade, "Maxed Trade: ON", "Maxed Trade: OFF")
    UpdateToggleButton(AutoBuyButton, AutoBuyEnabled, "Auto Buy: ON", "Auto Buy: OFF")
    RefreshRaidPopup()
    RefreshFruitPopup()

    if AutoBuyEnabled then
        SetAutoBuy(true, "Auto Buy restored from saved settings. Waiting for a chip-free state.", false)
    end

    -- GetFruits provides the server's real StorageKey/price catalogue used by LoadFruit.
    task.spawn(function()
        local Ok, Result = pcall(function()
            return CommF:InvokeServer("GetFruits", false)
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
        SaveRaidSettings()
    end)

    return {
        SetAutoBuy = SetAutoBuy,
        SetAutoLoadFruit = SetAutoLoadFruit,
        SetAllowMaxedTrade = SetAllowMaxedTrade,
        GetSelectedRaid = function() return SelectedRaid end,
        GetSelectedFruit = function() return SelectedFruitOrder[1] end,
        GetSelectedFruits = function() return GetSelectedFruitNames() end,
        Stop = StopRaidPreparation,
    }
end
