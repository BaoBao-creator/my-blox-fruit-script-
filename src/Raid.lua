-- Blox Fruits | Normal Raid Chip Preparation
-- Raid controller: Normal chip preparation, summon activation, island clear, and awakening.

return function(Context)
    local LocalPlayer = Context.LocalPlayer
    local ReplicatedStorage = Context.ReplicatedStorage
    local CommF = Context.CommF
    local State = Context.State
    local Generation = Context.Generation
    local UI = Context.UI
    local Page = UI and UI.RaidPage
    local FruitStorage = Context.FruitStorage
    local Workspace = Context.Workspace or workspace
    local Movement = Context.Movement
    local WeaponUtils = Context.WeaponUtils
    local Bring = Context.Bring
    local EnemyFolder = Context.Enemies or Workspace:FindFirstChild("Enemies")

    local RAID_MARKER_MAX_DISTANCE = 4500
    local RAID_ENEMY_MAX_DISTANCE = 1000
    local RAID_HOVER_HEIGHT = 60
    local RAID_FARM_HOVER_OFFSET = 22
    local RAID_FARM_MOVE_SPEED = 220
    local RAID_SPECIAL_MIN_MAX_HEALTH = 15000
    local RAID_FARM_TOOL_RETRY_INTERVAL = 0.5
    local RAID_MOVE_SPEED = 180
    local RAID_WORK_INTERVAL = 0.2
    local SUMMON_RETRY_INTERVAL = 14
    local RAID_SUMMON_START_TIMEOUT = 30
    local RAID_SUMMON_STREAM_TIMEOUT = 15
    local RAID_EXIT_RETURN_RADIUS = 800
    local RAID_EXIT_TELEPORT_STEP = 500
    local RAID_EXIT_TELEPORT_DISTANCE = 900
    local RAID_EXIT_POLL_INTERVAL = 0.1
    local AWAKEN_MAX_ATTEMPTS = 30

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
    local RaidSummonPendingUntil = 0
    local RaidReturnPosition = nil
    local RaidFinishPosition = nil
    local RaidExitPending = false
    local RaidExitMonitorToken = 0

    -- Session-only controls: never auto-resume these actions after a reload.
    local AutoActivateEnabled = false
    local AutoActivateToken = 0
    local AutoActivateNextAt = 0
    local AutoActivateBusy = false
    local SummonMovementOwned = false

    local AutoRaidEnabled = false
    local AutoRaidToken = 0
    local AutoRaidMoveBusy = false
    local AutoRaidMovementOwned = false
    local AutoRaidMoveEpoch = 0
    local AutoRaidMoveRetryAt = 0
    local AutoRaidMovingToIslandIndex = nil
    local AutoRaidCurrentIslandIndex = nil
    local AutoRaidCombatMoveBusy = false
    local AutoRaidCombatMoveEpoch = 0
    local AutoRaidCombatMovingTarget = nil
    local AutoRaidCombatMoveRetryAt = 0
    local RaidFarmTool = nil
    local RaidFarmToolCategory = nil
    local RaidFarmToolCharacter = nil
    local RaidFarmToolRetryAt = 0

    local AutoAwakenEnabled = false
    local AutoAwakenToken = 0
    local AutoAwakenBusy = false
    local LastRaidFinishedAt = nil
    local RaidFinishHandledAt = nil

    local AutoFarmPauseCaptured = false
    local AutoFarmWasEnabled = false
    local RaidFlightHoldCaptured = false
    local PauseAutoFarmForRaid
    local RestoreAutoFarmAfterRaid

    local Card
    local RaidButton
    local FruitButton
    local RaidPopup
    local FruitPopup
    local AutoLoadButton
    local MaxedTradeButton
    local AutoBuyButton
    local AutoActivateButton
    local AutoRaidButton
    local AutoAwakenButton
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

        if IsRaidActive() or RaidExitPending or RaidSummonPendingUntil > os.clock() then
            return "wait", "Raid activation or a running Raid is in progress. Auto Buy is paused until it finishes."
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

        -- Recheck after fruit preparation because the Raid can start while storage calls yield.
        if IsRaidActive() or RaidExitPending or RaidSummonPendingUntil > os.clock() or AutoActivateBusy then
            return "wait", "Raid activation or a running Raid is in progress. Chip purchase was skipped."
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

                if IsRaidActive() or RaidExitPending or RaidSummonPendingUntil > os.clock() or AutoActivateBusy then
                    if AutoBuyPauseReason ~= "raid" then
                        SetStatus("Raid activation / Raid in progress • Auto Buy is paused; no extra chip will be purchased.")
                    end
                    AutoBuyPauseReason = "raid"
                    AutoBuyNextAt = os.clock() + 1

                elseif GetChipTool() then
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


    -- Raid summon and execution --------------------------------------------
    local function GetSeaId()
        return Movement and type(Movement.GetSeaId) == "function"
            and Movement.GetSeaId()
            or nil
    end

    local function GetWorldPosition(Value)
        if not Value then
            return nil
        end

        if Value:IsA("BasePart") then
            return Value.Position
        elseif Value:IsA("Attachment") then
            return Value.WorldPosition
        elseif Value:IsA("Model") then
            local Ok, Pivot = pcall(function()
                return Value:GetPivot()
            end)
            if Ok then
                return Pivot.Position
            end
        end

        local Part = Value:FindFirstChildWhichIsA("BasePart", true)
        return Part and Part.Position or nil
    end

    local function GetRaidIslandMarkers()
        local WorldOrigin = Workspace:FindFirstChild("_WorldOrigin")
        local Locations = WorldOrigin and WorldOrigin:FindFirstChild("Locations")
        local Root = Movement and Movement.GetRoot and Movement.GetRoot()
        local Markers = {}

        if not Locations or not Root then
            return Markers
        end

        -- Public Raid scripts identify currently spawned/nearby island markers
        -- with a 4,500-stud player-distance window, not NPC counts at each marker.
        for _, Marker in ipairs(Locations:GetChildren()) do
            local Index = tonumber(Marker.Name:match("^Island ([1-5])$"))
            local Position = Index and GetWorldPosition(Marker)
            if Position then
                local Distance = (Position - Root.Position).Magnitude
                if Distance <= RAID_MARKER_MAX_DISTANCE then
                    Markers[#Markers + 1] = {
                        Instance = Marker,
                        Index = Index,
                        Name = Marker.Name,
                        Position = Position,
                        Distance = Distance,
                    }
                end
            end
        end

        -- Raid progression exposes later island markers as the run advances.
        -- Prefer the highest numbered marker in range (Island 5 -> Island 1).
        table.sort(Markers, function(A, B)
            return A.Index > B.Index
        end)
        return Markers
    end

    local function GetRaidEnemySnapshot()
        if not EnemyFolder or not EnemyFolder.Parent then
            EnemyFolder = Workspace:FindFirstChild("Enemies")
        end

        local Root = Movement and Movement.GetRoot and Movement.GetRoot()
        if not Root then
            return {}
        end

        local Targets = {}
        -- After moving to the active island, use the nearby-NPC radius from
        -- public Raid scripts rather than assigning NPCs to stale/overlapping markers.
        for _, Model in ipairs(EnemyFolder and EnemyFolder:GetChildren() or {}) do
            if Model:IsA("Model") then
                local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                local EnemyRoot = Model:FindFirstChild("HumanoidRootPart")
                    or Model.PrimaryPart

                if Humanoid and Humanoid.Health > 0
                    and EnemyRoot and EnemyRoot:IsA("BasePart")
                    and (EnemyRoot.Position - Root.Position).Magnitude <= RAID_ENEMY_MAX_DISTANCE then
                    Targets[#Targets + 1] = {
                        Model = Model,
                        Humanoid = Humanoid,
                        Root = EnemyRoot,
                    }
                end
            end
        end

        return Targets
    end

    -- In Raid, only Tanky variants and the themed Master boss use the
    -- user-requested local instant-kill path. Normal mobs go through the
    -- same equipped-weapon + RegisterAttack/RegisterHit path as Auto Farm.
    local function IsRaidInstantKillTarget(Target)
        local Model = Target and Target.Model
        local Humanoid = Target and Target.Humanoid
        if not Model or not Humanoid then
            return false
        end

        local Name = string.lower(tostring(Model.Name or ""))
        if Name:match("^tanky%s+") or Name == "raid boss" or Name:find(" master", 1, true) then
            return true
        end

        local MaxHealth = tonumber(Humanoid.MaxHealth)
        return MaxHealth ~= nil and MaxHealth >= RAID_SPECIAL_MIN_MAX_HEALTH
    end

    local function SetRaidNormalAttack(Enabled, MobName)
        if Enabled and type(MobName) == "string" and MobName ~= "" then
            if type(State.SetAutoFarmAttack) == "function" then
                State.SetAutoFarmAttack(true, MobName)
            else
                State.AutoFarmAttackEnabled = true
                State.AutoFarmTargetName = MobName
            end
            return
        end

        if type(State.SetAutoFarmAttack) == "function" then
            State.SetAutoFarmAttack(false)
        else
            State.AutoFarmAttackEnabled = false
        end

        -- FastAttack is target-name driven; clear the filter as well as the
        -- boolean, otherwise its worker would keep attacking the old mob type.
        if type(State.SetAutoFarmTargetName) == "function" then
            State.SetAutoFarmTargetName(nil)
        else
            State.AutoFarmTargetName = nil
        end
    end

    local function StopRaidCombatMovement()
        local WasBusy = AutoRaidCombatMoveBusy
        AutoRaidCombatMoveEpoch = AutoRaidCombatMoveEpoch + 1
        AutoRaidCombatMoveBusy = false
        AutoRaidCombatMovingTarget = nil
        AutoRaidCombatMoveRetryAt = 0

        if WasBusy and Movement and type(Movement.Stop) == "function" then
            Movement.Stop()
        end
    end

    local function EquipRaidFarmWeapon()
        if not WeaponUtils then
            return false
        end

        local Character = LocalPlayer.Character
        local Category = Context.Config.FarmWeapon or "Melee"
        if RaidFarmToolCategory ~= Category or RaidFarmToolCharacter ~= Character then
            RaidFarmTool = nil
            RaidFarmToolCategory = Category
            RaidFarmToolCharacter = Character
            RaidFarmToolRetryAt = 0
        end

        if RaidFarmTool and RaidFarmTool.Parent == Character then
            return true
        end

        local Now = os.clock()
        if Now < RaidFarmToolRetryAt then
            return false
        end

        RaidFarmToolRetryAt = Now + RAID_FARM_TOOL_RETRY_INTERVAL
        local Tool = WeaponUtils.Equip(Category)
        if Tool and Tool.Parent == Character then
            RaidFarmTool = Tool
            RaidFarmToolRetryAt = 0
            return true
        end

        RaidFarmTool = nil
        return false
    end

    local RAID_SUMMON_APPROACH = {
        [2] = {
            Name = "Hot and Cold Raid area",
            Position = Vector3.new(-6438.73535, 250.645355, -4501.50684),
        },
        [3] = {
            Name = "Castle on the Sea Raid area",
            Position = Vector3.new(-5017.40869, 314.844055, -2823.0127),
            Entrance = Vector3.new(-5075.50927734375, 314.5155029296875, -3150.0224609375),
        },
    }

    local function GetSummonClickDetector()
        local SeaId = GetSeaId()
        local Map = Workspace:FindFirstChild("Map")
        if not Map then
            return nil, "Map is not available."
        end

        local SummonRoot
        if SeaId == 2 then
            local CircleIsland = Map:FindFirstChild("CircleIsland")
            SummonRoot = CircleIsland and CircleIsland:FindFirstChild("RaidSummon2")
        elseif SeaId == 3 then
            local BoatCastle = Map:FindFirstChild("Boat Castle")
            SummonRoot = BoatCastle and BoatCastle:FindFirstChild("RaidSummon2")
        else
            return nil, "Raid activation is supported only in Sea 2 and Sea 3."
        end

        if not SummonRoot then
            return nil, "Raid summon button is not present in this Sea."
        end

        local Button = SummonRoot:FindFirstChild("Button")
        local Main = Button and Button:FindFirstChild("Main")
        local Detector = Main and Main:FindFirstChildOfClass("ClickDetector")
            or SummonRoot:FindFirstChildWhichIsA("ClickDetector", true)
        if not Detector then
            return nil, "Raid summon ClickDetector is missing."
        end

        local Part = Detector.Parent
        if not Part or not Part:IsA("BasePart") then
            Part = Detector:FindFirstAncestorWhichIsA("BasePart")
        end
        if not Part then
            return nil, "Raid summon ClickDetector has no BasePart."
        end

        -- Use the ClickDetector's actual BasePart/ancestor as the target,
        -- not the Raid island origin or an assumed button coordinate.
        return Detector, Part.Position, Part
    end

    local function MoveToRaidSummonArea(Token)
        local SeaId = GetSeaId()
        local Approach = RAID_SUMMON_APPROACH[SeaId]
        if not Approach then
            return false, "Auto Activate supports only Sea 2 and Sea 3."
        end

        if not Movement or type(Movement.MoveTo) ~= "function"
            or type(Movement.GetRoot) ~= "function" then
            return false, "Movement module is unavailable."
        end

        if SeaId == 3 and Approach.Entrance then
            -- Castle on the Sea is approached through the game's entrance gate
            -- before the short final flight to the Raid summon platform.
            SetStatus("Auto Activate • requesting the Castle on the Sea entrance...")
            pcall(function()
                CommF:InvokeServer("requestEntrance", Approach.Entrance)
            end)
            task.wait(0.35)
        end

        if not AutoActivateEnabled
            or AutoActivateToken ~= Token
            or not IsCurrentGeneration() then
            return false, "Auto Activate stopped before reaching the Raid area."
        end

        local Root = Movement.GetRoot()
        if not Root then
            return false, "Character root is unavailable."
        end

        if (Root.Position - Approach.Position).Magnitude > 12 then
            SetStatus("Auto Activate • flying to " .. Approach.Name .. "...")
            SummonMovementOwned = true
            local Moved, MoveError = Movement.MoveTo(Approach.Position, 220, true)
            if not Moved then
                return false, "Could not reach " .. Approach.Name .. ": " .. tostring(MoveError)
            end
        else
            Movement.HoldPosition(Approach.Position)
        end

        return true, Approach
    end

    local function WaitForSummonClickDetector(Token, Approach)
        local Deadline = os.clock() + RAID_SUMMON_STREAM_TIMEOUT
        local LastMessageAt = 0
        local LastError = nil

        repeat
            if not AutoActivateEnabled
                or AutoActivateToken ~= Token
                or not IsCurrentGeneration()
                or IsRaidActive() then
                return nil, nil, nil, "Auto Activate stopped while waiting for the summon button."
            end

            local Detector, ButtonPosition, ButtonPart = GetSummonClickDetector()
            if Detector then
                return Detector, ButtonPosition, ButtonPart
            end

            LastError = ButtonPosition
            if os.clock() - LastMessageAt >= 1 then
                SetStatus("Auto Activate • reached " .. Approach.Name
                    .. " • waiting for RaidSummon2.Button.Main.ClickDetector...")
                LastMessageAt = os.clock()
            end
            task.wait(0.25)
        until os.clock() >= Deadline

        return nil, nil, nil, "Reached " .. Approach.Name
            .. " but the summon button did not appear after "
            .. tostring(RAID_SUMMON_STREAM_TIMEOUT) .. " seconds. Last lookup: "
            .. tostring(LastError)
    end

    local function CacheRaidReturnPosition()
        if RaidReturnPosition then
            return true
        end

        local _, Position = GetSummonClickDetector()
        if typeof(Position) == "Vector3" then
            RaidReturnPosition = Position
            return true
        end
        return false
    end

    local function GetExecutorFunction(Name)
        local Env = Context.Env
        local Candidate = type(Env) == "table" and Env[Name] or nil
        if type(Candidate) == "function" then
            return Candidate
        end

        local Ok, GlobalCandidate = pcall(function()
            return _G[Name]
        end)
        if Ok and type(GlobalCandidate) == "function" then
            return GlobalCandidate
        end
        return nil
    end

    local function EquipChip()
        local Tool = GetChipTool()
        local Character = LocalPlayer.Character
        local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
        if not Tool or not Character or not Humanoid then
            return false, "Special Microchip or character is unavailable."
        end

        if Tool.Parent ~= Character then
            local Ok, ErrorMessage = pcall(function()
                Humanoid:EquipTool(Tool)
            end)
            if not Ok then
                return false, tostring(ErrorMessage)
            end
        end

        if Tool.Parent ~= Character then
            return false, "Special Microchip could not be equipped."
        end
        return true
    end

    local function FireSummonClick(Detector)
        local FireClickDetector = GetExecutorFunction("fireclickdetector")
        if not FireClickDetector then
            return false, "Executor does not expose fireclickdetector."
        end

        local Ok, ErrorMessage = pcall(function()
            FireClickDetector(Detector)
        end)
        if not Ok then
            return false, "Raid summon click failed: " .. tostring(ErrorMessage)
        end
        return true
    end

    local function AttemptActivateChip(Token)
        if AutoActivateBusy or IsRaidActive() or os.clock() < AutoActivateNextAt then
            return
        end

        if not GetChipTool() then
            SetStatus("Auto Activate is ON • waiting for a Special Microchip.")
            return
        end

        AutoActivateBusy = true
        AutoActivateNextAt = os.clock() + SUMMON_RETRY_INTERVAL

        task.spawn(function()
            local CallOk, Activated, Message = pcall(function()
                local Equipped, EquipError = EquipChip()
                if not Equipped then
                    return false, EquipError
                end

                local Root = Movement and Movement.GetRoot and Movement.GetRoot()
                if not Root then
                    return false, "Character root is unavailable."
                end

                PauseAutoFarmForRaid()

                -- First fly to the actual Raid hub for this Sea. Only then look
                -- for the streamed summon button; do not require it from far away.
                local ReachedArea, ApproachOrError = MoveToRaidSummonArea(Token)
                if not ReachedArea then
                    return false, ApproachOrError
                end

                local Detector, ButtonPosition, ButtonPart, DetectorError =
                    WaitForSummonClickDetector(Token, ApproachOrError)
                if not Detector then
                    return false, DetectorError
                end

                Root = Movement.GetRoot()
                if not Root then
                    return false, "Character root is unavailable after reaching the Raid area."
                end

                if (ButtonPosition - Root.Position).Magnitude > 8 then
                    SetStatus("Auto Activate • found "
                        .. ButtonPart:GetFullName()
                        .. " at " .. tostring(ButtonPosition)
                        .. " • moving into ClickDetector range.")
                    SummonMovementOwned = true
                    local Moved, MoveError = Movement.MoveTo(
                        ButtonPosition + Vector3.new(0, 3, 0),
                        220,
                        true
                    )
                    if not Moved then
                        return false, "Could not reach the summon button: " .. tostring(MoveError)
                    end
                end

                if not AutoActivateEnabled
                    or AutoActivateToken ~= Token
                    or not IsCurrentGeneration()
                    or IsRaidActive() then
                    return false, "Auto Activate stopped before clicking."
                end

                local ReEquipped, ReEquipError = EquipChip()
                if not ReEquipped then
                    return false, ReEquipError
                end
                task.wait(0.1)

                -- Lock Auto Buy as soon as the summon interaction is sent; the chip may
                -- disappear before StartTimer reaches the client.
                RaidSummonPendingUntil = os.clock() + RAID_SUMMON_START_TIMEOUT
                local Clicked, ClickError = FireSummonClick(Detector)
                if not Clicked then
                    RaidSummonPendingUntil = 0
                    return false, ClickError
                end

                RaidReturnPosition = ButtonPosition
                AutoActivateNextAt = os.clock() + 20
                task.spawn(function()
                    local Deadline = os.clock() + 20
                    while State.Generation == Generation
                        and IsCurrentGeneration()
                        and AutoActivateToken == Token
                        and not IsRaidActive()
                        and os.clock() < Deadline do
                        task.wait(0.25)
                    end

                    if State.Generation == Generation
                        and IsCurrentGeneration()
                        and AutoActivateToken == Token
                        and not IsRaidActive() then
                        RestoreAutoFarmAfterRaid()
                    end
                end)

                return true, "Summon click sent. Waiting for the Raid StartTimer event."
            end)

            AutoActivateBusy = false
            if not AutoActivateEnabled
                or AutoActivateToken ~= Token
                or not IsCurrentGeneration() then
                return
            end

            if not CallOk or not Activated then
                if SummonMovementOwned and Movement and type(Movement.Stop) == "function" then
                    Movement.Stop()
                end
                SummonMovementOwned = false
            end

            if not CallOk then
                if not IsRaidActive() then
                    RestoreAutoFarmAfterRaid()
                end
                SetStatus("Auto Activate error: " .. tostring(Activated), true)
            elseif Activated then
                SetStatus(tostring(Message))
            else
                if not IsRaidActive() then
                    RestoreAutoFarmAfterRaid()
                end
                SetStatus(tostring(Message or "Could not activate the Raid chip."), true)
            end
        end)
    end

    local function SetAutoActivate(Enabled)
        local ShouldEnable = Enabled == true
        if ShouldEnable and GetSeaId() ~= 2 and GetSeaId() ~= 3 then
            SetStatus("Auto Activate requires Sea 2 or Sea 3.", true)
            return
        end

        AutoActivateEnabled = ShouldEnable
        AutoActivateToken = AutoActivateToken + 1
        local Token = AutoActivateToken

        UpdateToggleButton(
            AutoActivateButton,
            AutoActivateEnabled,
            "Auto Activate: ON",
            "Auto Activate: OFF"
        )

        if not AutoActivateEnabled then
            if SummonMovementOwned and Movement and type(Movement.Stop) == "function" then
                Movement.Stop()
            end
            SummonMovementOwned = false
            if not IsRaidActive() then
                RestoreAutoFarmAfterRaid()
            end
            SetStatus("Auto Activate is OFF.")
            return
        end

        SetStatus("Auto Activate is ON • it will equip and click only when a chip is held.")
        task.spawn(function()
            while AutoActivateEnabled
                and AutoActivateToken == Token
                and IsCurrentGeneration() do
                if not IsRaidActive() then
                    AttemptActivateChip(Token)
                end
                task.wait(0.25)
            end
        end)
    end

    PauseAutoFarmForRaid = function()
        if not AutoFarmPauseCaptured then
            AutoFarmWasEnabled = Context.Config.AutoFarmEnabled == true
            AutoFarmPauseCaptured = true
        end

        if Context.Config.AutoFarmEnabled
            and type(State.SetAutoFarmEnabled) == "function" then
            State.SetAutoFarmEnabled(false)
        end

        -- Counteract gravity during the long vertical Raid tween so network
        -- physics does not repeatedly pull the character down mid-flight.
        if Movement and type(Movement.SetAutoFarmFlight) == "function" then
            Movement.SetAutoFarmFlight(true)
        end

        -- When no Auto Raid movement worker is active, hold the current air position
        -- once for the entire Raid instead of releasing the character above lava.
        if IsRaidActive() and not AutoRaidEnabled and not RaidFlightHoldCaptured
            and Movement and type(Movement.GetRoot) == "function"
            and type(Movement.HoldPosition) == "function" then
            local Root = Movement.GetRoot()
            if Root then
                Movement.HoldPosition(Root.Position)
                RaidFlightHoldCaptured = true
            end
        end
    end

    RestoreAutoFarmAfterRaid = function()
        if RaidExitPending then
            -- Finished is sent before the character's return teleport; do not
            -- clear the previous Auto Farm state or release flight yet.
            return false
        end

        local ShouldRestore = AutoFarmPauseCaptured and AutoFarmWasEnabled
        AutoFarmPauseCaptured = false
        AutoFarmWasEnabled = false
        RaidFlightHoldCaptured = false

        if ShouldRestore
            and State.Generation == Generation
            and IsCurrentGeneration()
            and type(State.SetAutoFarmEnabled) == "function" then
            State.SetAutoFarmEnabled(true)
            return true
        end

        -- Auto Farm may have been OFF before Raid; release Raid-only flight.
        RaidFlightHoldCaptured = false
        if Movement and type(Movement.SetAutoFarmFlight) == "function" then
            Movement.SetAutoFarmFlight(false)
        end
        return false
    end

    local function StopAutoRaidMovement()
        StopRaidCombatMovement()
        SetRaidNormalAttack(false)
        AutoRaidMoveEpoch = AutoRaidMoveEpoch + 1
        if (AutoRaidMovementOwned or RaidFlightHoldCaptured or RaidExitPending)
            and Movement and type(Movement.Stop) == "function" then
            Movement.Stop()
        end
        AutoRaidMovementOwned = false
        AutoRaidMoveBusy = false
        AutoRaidMovingToIslandIndex = nil
        AutoRaidCurrentIslandIndex = nil
        AutoRaidMoveRetryAt = 0
        if IsRaidActive() or RaidExitPending then
            -- Keep vertical lift active through the end animation. During the
            -- post-Finished teleport window, do not anchor the old Raid position:
            -- AlignPosition could pull the character back from the server teleport.
            if Movement and type(Movement.SetAutoFarmFlight) == "function" then
                Movement.SetAutoFarmFlight(true)
            end
            if IsRaidActive() then
                local Root = Movement and Movement.GetRoot and Movement.GetRoot()
                if Root and Movement and type(Movement.HoldPosition) == "function" then
                    Movement.HoldPosition(Root.Position)
                    RaidFlightHoldCaptured = true
                end
            else
                RaidFlightHoldCaptured = false
            end
        else
            RaidFlightHoldCaptured = false
            if Movement and type(Movement.SetAutoFarmFlight) == "function" then
                Movement.SetAutoFarmFlight(false)
            end
        end
    end

    local function RunAutoRaidStep(Token)
        if not AutoRaidEnabled
            or AutoRaidToken ~= Token
            or not IsCurrentGeneration()
            or not IsRaidActive() then
            return
        end

        local Markers = GetRaidIslandMarkers()
        if #Markers == 0 then
            StopRaidCombatMovement()
            SetRaidNormalAttack(false)
            SetStatus("Auto Raid • waiting for a nearby Island 1–5 marker (within 4,500 studs).")
            return
        end

        local DesiredMarker = Markers[1]
        local IslandPosition = DesiredMarker.Position
        local IslandHoverPosition = IslandPosition + Vector3.new(0, RAID_HOVER_HEIGHT, 0)
        local Root = Movement and Movement.GetRoot and Movement.GetRoot()
        if not Root then
            SetStatus("Auto Raid • character root is unavailable.", true)
            return
        end

        -- A newly exposed later island takes priority over both the previous
        -- island hover and any normal-mob combat movement.
        if AutoRaidMoveBusy
            and AutoRaidMovingToIslandIndex ~= DesiredMarker.Index then
            AutoRaidMoveEpoch = AutoRaidMoveEpoch + 1
            if Movement and type(Movement.Stop) == "function" then
                Movement.Stop()
            end
            AutoRaidMoveBusy = false
            AutoRaidMovingToIslandIndex = nil
        end

        if AutoRaidMoveBusy then
            return
        end

        if AutoRaidCurrentIslandIndex ~= DesiredMarker.Index then
            StopRaidCombatMovement()
            SetRaidNormalAttack(false)

            if (Root.Position - IslandHoverPosition).Magnitude > 10 then
                if os.clock() >= AutoRaidMoveRetryAt then
                    AutoRaidMoveBusy = true
                    AutoRaidMovementOwned = true
                    AutoRaidMovingToIslandIndex = DesiredMarker.Index
                    local MoveEpoch = AutoRaidMoveEpoch
                    local MovingMarker = DesiredMarker

                    task.spawn(function()
                        local CallOk, Moved, MoveError = pcall(function()
                            return Movement.MoveTo(IslandHoverPosition, RAID_MOVE_SPEED, true)
                        end)

                        if AutoRaidToken ~= Token or AutoRaidMoveEpoch ~= MoveEpoch then
                            return
                        end
                        AutoRaidMoveBusy = false
                        AutoRaidMovingToIslandIndex = nil
                        if not AutoRaidEnabled or not IsCurrentGeneration() or not IsRaidActive() then
                            return
                        end

                        if CallOk and Moved then
                            AutoRaidCurrentIslandIndex = MovingMarker.Index
                            SetStatus("Auto Raid • stable hover above " .. MovingMarker.Name
                                .. " • " .. tostring(RAID_HOVER_HEIGHT) .. " studs.")
                        else
                            AutoRaidMoveRetryAt = os.clock() + 1.5
                            SetStatus("Auto Raid island movement failed: "
                                .. tostring(CallOk and MoveError or Moved), true)
                        end
                    end)
                end
                return
            end

            AutoRaidCurrentIslandIndex = DesiredMarker.Index
            AutoRaidMovingToIslandIndex = nil
        end

        local Targets = GetRaidEnemySnapshot()
        if #Targets == 0 then
            StopRaidCombatMovement()
            SetRaidNormalAttack(false)
            if Movement and type(Movement.HoldPosition) == "function" then
                Movement.HoldPosition(IslandHoverPosition)
            end
            SetStatus("Auto Raid • above " .. DesiredMarker.Name
                .. " • no NPCs within " .. tostring(RAID_ENEMY_MAX_DISTANCE)
                .. " studs; scanning for the next island marker.")
            return
        end

        local InstantKillAttempts = 0
        local RegularTargets = {}
        for _, Target in ipairs(Targets) do
            local Model = Target.Model
            local Humanoid = Target.Humanoid
            local EnemyRoot = Target.Root

            if Model.Parent == EnemyFolder
                and Humanoid.Parent
                and Humanoid.Health > 0 then
                if IsRaidInstantKillTarget(Target) then
                    local Ok = pcall(function()
                        Humanoid.Health = 0
                    end)
                    if Ok then
                        InstantKillAttempts = InstantKillAttempts + 1
                    end
                elseif EnemyRoot and EnemyRoot.Parent then
                    local Offset = EnemyRoot.Position - Root.Position
                    Target.DistanceSquared = Offset:Dot(Offset)
                    RegularTargets[#RegularTargets + 1] = Target
                end
            end
        end

        if #RegularTargets == 0 then
            StopRaidCombatMovement()
            SetRaidNormalAttack(false)
            if Movement and type(Movement.HoldPosition) == "function" then
                Movement.HoldPosition(IslandHoverPosition)
            end
            SetStatus("Auto Raid • " .. DesiredMarker.Name
                .. " • instant-kill attempted on " .. tostring(InstantKillAttempts)
                .. " Tanky/Boss NPC(s); waiting for regular mobs or the next wave.")
            return
        end

        table.sort(RegularTargets, function(A, B)
            return A.DistanceSquared < B.DistanceSquared
        end)

        local Target = RegularTargets[1]
        local Model = Target.Model
        local EnemyRoot = Target.Root
        if AutoRaidCombatMoveBusy and AutoRaidCombatMovingTarget ~= Model then
            StopRaidCombatMovement()
        end

        if AutoRaidCombatMoveBusy then
            SetStatus("Auto Raid • moving above regular mob " .. Model.Name .. ".")
            return
        end

        local HoverPosition = Vector3.new(
            EnemyRoot.Position.X,
            EnemyRoot.Position.Y + RAID_FARM_HOVER_OFFSET,
            EnemyRoot.Position.Z
        )
        local HorizontalOffset = Vector3.new(
            Root.Position.X - HoverPosition.X,
            0,
            Root.Position.Z - HoverPosition.Z
        )

        if HorizontalOffset.Magnitude > 14 then
            SetRaidNormalAttack(false)
            if os.clock() >= AutoRaidCombatMoveRetryAt then
                AutoRaidCombatMoveBusy = true
                AutoRaidCombatMovingTarget = Model
                local MoveEpoch = AutoRaidCombatMoveEpoch

                task.spawn(function()
                    local CallOk, Moved, MoveError = pcall(function()
                        return Movement.MoveTo(HoverPosition, RAID_FARM_MOVE_SPEED, true)
                    end)

                    if AutoRaidToken ~= Token or AutoRaidCombatMoveEpoch ~= MoveEpoch then
                        return
                    end
                    AutoRaidCombatMoveBusy = false
                    AutoRaidCombatMovingTarget = nil
                    if not AutoRaidEnabled or not IsCurrentGeneration() or not IsRaidActive() then
                        return
                    end

                    if CallOk and Moved then
                        local ArrivalRoot = Movement.GetRoot()
                        if ArrivalRoot then
                            Movement.HoldPosition(HoverPosition)
                        end
                        AutoRaidCombatMoveRetryAt = 0
                    else
                        AutoRaidCombatMoveRetryAt = os.clock() + 1.5
                        SetStatus("Auto Raid combat movement failed: "
                            .. tostring(CallOk and MoveError or Moved), true)
                    end
                end)
            else
                SetStatus("Auto Raid • waiting to retry movement toward " .. Model.Name .. ".")
            end
            return
        end

        AutoRaidCombatMoveRetryAt = 0
        if Movement and type(Movement.HoldPosition) == "function" then
            Movement.HoldPosition(HoverPosition)
        end

        if not EquipRaidFarmWeapon() then
            SetRaidNormalAttack(false)
            SetStatus("Auto Raid • waiting for the selected Auto Farm weapon ("
                .. tostring(Context.Config.FarmWeapon or "Melee") .. ").")
            return
        end

        -- Reuse Auto Farm's real hit pipeline. FastAttack filters to this normal
        -- Raid mob name and submits RegisterAttack/RegisterHit, not a local HP write.
        SetRaidNormalAttack(true, Model.Name)

        if Context.Config.AutoFarmBringEnabled == true
            and Bring
            and type(Bring.Bring) == "function" then
            Bring.Bring(
                Model.Name,
                Model,
                Context.Config.FarmBringDistance or 200,
                9,
                Context.Config.AttackRange or 60
            )
        end

        SetStatus("Auto Raid • " .. DesiredMarker.Name
            .. " • Auto Farm combat: " .. Model.Name
            .. " • instant-kill attempted on " .. tostring(InstantKillAttempts)
            .. " Tanky/Boss NPC(s).")
    end

    local function SetAutoRaid(Enabled)
        local ShouldEnable = Enabled == true
        if ShouldEnable and GetSeaId() ~= 2 and GetSeaId() ~= 3 then
            SetStatus("Auto Raid requires Sea 2 or Sea 3.", true)
            return
        end

        if AutoRaidEnabled == ShouldEnable then
            UpdateToggleButton(
                AutoRaidButton,
                AutoRaidEnabled,
                "Auto Raid: ON",
                "Auto Raid: OFF"
            )
            return
        end

        AutoRaidEnabled = ShouldEnable
        AutoRaidToken = AutoRaidToken + 1
        State.RaidAutomationEnabled = AutoRaidEnabled

        UpdateToggleButton(
            AutoRaidButton,
            AutoRaidEnabled,
            "Auto Raid: ON",
            "Auto Raid: OFF"
        )

        if not AutoRaidEnabled then
            StopAutoRaidMovement()
            if not IsRaidActive() then
                RestoreAutoFarmAfterRaid()
            end
            SetStatus(IsRaidActive()
                and "Auto Raid is OFF • current Raid will continue manually."
                or "Auto Raid is OFF.")
            return
        end

        AutoRaidMovingToIslandIndex = nil
        AutoRaidCurrentIslandIndex = nil
        AutoRaidMoveRetryAt = 0
        RaidFlightHoldCaptured = false
        if IsRaidActive() then
            PauseAutoFarmForRaid()
        end

        local Token = AutoRaidToken
        SetStatus("Auto Raid is ON • waiting for an active Raid.")
        task.spawn(function()
            while AutoRaidEnabled
                and AutoRaidToken == Token
                and IsCurrentGeneration() do
                if IsRaidActive() then
                    PauseAutoFarmForRaid()
                    local Ok, ErrorMessage = pcall(RunAutoRaidStep, Token)
                    if not Ok then
                        SetStatus("Auto Raid error: " .. tostring(ErrorMessage), true)
                    end
                end
                task.wait(RAID_WORK_INTERVAL)
            end
        end)
    end

    local function StartAutoAwaken()
        if not AutoAwakenEnabled or AutoAwakenBusy or not IsCurrentGeneration() then
            return
        end

        AutoAwakenBusy = true
        local Token = AutoAwakenToken
        task.spawn(function()
            task.wait(1)

            if not AutoAwakenEnabled
                or AutoAwakenToken ~= Token
                or not IsCurrentGeneration() then
                if AutoAwakenToken == Token then
                    AutoAwakenBusy = false
                end
                return
            end

            -- Check once, then stop as soon as the server says there is nothing more to awaken.
            pcall(function()
                CommF:InvokeServer("Awakener", "Check")
            end)

            local Awakened = 0
            local StopReason = nil
            for _ = 1, AWAKEN_MAX_ATTEMPTS do
                if not AutoAwakenEnabled
                    or AutoAwakenToken ~= Token
                    or not IsCurrentGeneration() then
                    StopReason = "Auto Awaken was turned off."
                    break
                end

                local Ok, Result = pcall(function()
                    return CommF:InvokeServer("Awakener", "Awaken")
                end)

                if not Ok then
                    StopReason = "Awakener request failed: " .. tostring(Result)
                    break
                end

                if Result == 1 or Result == true then
                    Awakened = Awakened + 1
                else
                    StopReason = "No more abilities are available to awaken."
                    break
                end

                task.wait(0.25)
            end

            if AutoAwakenToken == Token then
                AutoAwakenBusy = false
                RestoreAutoFarmAfterRaid()
            end
            if AutoAwakenEnabled
                and AutoAwakenToken == Token
                and IsCurrentGeneration() then
                SetStatus(Awakened > 0
                    and ("Auto Awaken • awakened " .. tostring(Awakened) .. " ability/ies.")
                    or ("Auto Awaken • " .. tostring(StopReason or "nothing to awaken.")),
                    Awakened == 0)
            end
        end)
    end

    local function SetAutoAwaken(Enabled)
        AutoAwakenEnabled = Enabled == true
        AutoAwakenToken = AutoAwakenToken + 1

        UpdateToggleButton(
            AutoAwakenButton,
            AutoAwakenEnabled,
            "Auto Awaken: ON",
            "Auto Awaken: OFF"
        )

        if not AutoAwakenEnabled then
            AutoAwakenBusy = false
            if not IsRaidActive() then
                RestoreAutoFarmAfterRaid()
            end
            SetStatus("Auto Awaken is OFF.")
            return
        end

        SetStatus("Auto Awaken is ON • it will run after the next Raid finishes.")
        if LastRaidFinishedAt and os.clock() - LastRaidFinishedAt <= 60 then
            PauseAutoFarmForRaid()
            StartAutoAwaken()
        end
    end

    local function BeginRaidExitMonitor()
        RaidExitPending = true
        RaidExitMonitorToken = RaidExitMonitorToken + 1
        local Token = RaidExitMonitorToken

        CacheRaidReturnPosition()
        local Root = Movement and Movement.GetRoot and Movement.GetRoot()
        RaidFinishPosition = Root and Root.Position or nil

        -- Cancel the island hover, but keep anti-gravity running. The server's
        -- completion teleport must be free to move the character to the return point.
        StopAutoRaidMovement()
        if Movement and type(Movement.Stop) == "function" then
            Movement.Stop()
        end
        if Movement and type(Movement.SetAutoFarmFlight) == "function" then
            Movement.SetAutoFarmFlight(true)
        end

        SetStatus("Raid finished • keeping flight until the return teleport is detected.")
        task.spawn(function()
            local PreviousPosition = RaidFinishPosition
            while RaidExitPending
                and RaidExitMonitorToken == Token
                and IsCurrentGeneration() do
                local CurrentRoot = Movement and Movement.GetRoot and Movement.GetRoot()
                if CurrentRoot then
                    if Movement and type(Movement.SetAutoFarmFlight) == "function" then
                        Movement.SetAutoFarmFlight(true)
                    end

                    local Position = CurrentRoot.Position
                    local NearReturnPoint = RaidReturnPosition ~= nil
                        and (Position - RaidReturnPosition).Magnitude <= RAID_EXIT_RETURN_RADIUS
                    local StepDistance = PreviousPosition
                        and (Position - PreviousPosition).Magnitude or 0
                    local FinishDistance = RaidFinishPosition
                        and (Position - RaidFinishPosition).Magnitude or 0
                    local TeleportDetected = StepDistance >= RAID_EXIT_TELEPORT_STEP
                        and FinishDistance >= RAID_EXIT_TELEPORT_DISTANCE

                    if NearReturnPoint or TeleportDetected then
                        RaidExitPending = false
                        RaidExitMonitorToken = RaidExitMonitorToken + 1
                        RaidReturnPosition = nil
                        RaidFinishPosition = nil

                        SetStatus(NearReturnPoint
                            and "Raid exit confirmed • returned to the summon area."
                            or "Raid exit confirmed • return teleport detected.")
                        if not AutoAwakenBusy then
                            RestoreAutoFarmAfterRaid()
                        end
                        return
                    end

                    PreviousPosition = Position
                end

                task.wait(RAID_EXIT_POLL_INTERVAL)
            end
        end)
    end

    local function HandleRaidFinished()
        if RaidFinishHandledAt and os.clock() - RaidFinishHandledAt < 2 then
            return
        end

        RaidFinishHandledAt = os.clock()
        LastRaidFinishedAt = RaidFinishHandledAt
        RaidSummonPendingUntil = 0
        if AutoRaidEnabled then
            BeginRaidExitMonitor()
        else
            RaidExitPending = false
            RaidExitMonitorToken = RaidExitMonitorToken + 1
            RaidReturnPosition = nil
            RaidFinishPosition = nil
            StopAutoRaidMovement()
        end

        if SummonMovementOwned and Movement and type(Movement.Stop) == "function" then
            Movement.Stop()
        end
        SummonMovementOwned = false

        if AutoAwakenEnabled then
            SetStatus(RaidExitPending
                and "Raid finished • Auto Awaken is running; flight stays active until return teleport."
                or "Raid finished • Auto Awaken is running before Auto Farm resumes.")
            StartAutoAwaken()
        else
            RestoreAutoFarmAfterRaid()
            if RaidExitPending then
                SetStatus("Raid finished • flight and Auto Buy are waiting for the return teleport.")
            elseif AutoBuyEnabled then
                SetStatus("Raid finished • Auto Buy is ready to prepare the next chip.")
            else
                SetStatus("Raid finished.")
            end
        end
    end

    local function StopRaidPreparation()
        -- Loader teardown pauses the worker but must not overwrite the saved ON preference.
        local HadRaidFlightHold = RaidFlightHoldCaptured
        AutoBuyEnabled = false
        AutoBuyToken = AutoBuyToken + 1
        State.RaidAutoBuyEnabled = false
        PurchasePending = false
        PendingPurchaseUsesBeli = false
        PendingFruitLoadName = nil
        AutoBuyPauseReason = nil

        AutoActivateEnabled = false
        AutoActivateToken = AutoActivateToken + 1
        AutoRaidEnabled = false
        AutoRaidToken = AutoRaidToken + 1
        StopRaidCombatMovement()
        SetRaidNormalAttack(false)
        AutoAwakenEnabled = false
        AutoAwakenToken = AutoAwakenToken + 1
        AutoAwakenBusy = false
        RaidSummonPendingUntil = 0
        RaidExitPending = false
        RaidExitMonitorToken = RaidExitMonitorToken + 1
        RaidReturnPosition = nil
        RaidFinishPosition = nil
        RaidFlightHoldCaptured = false
        State.RaidAutomationEnabled = false
        AutoFarmWasEnabled = false
        AutoFarmPauseCaptured = false

        if (AutoRaidMovementOwned or SummonMovementOwned or HadRaidFlightHold)
            and Movement and type(Movement.Stop) == "function" then
            Movement.Stop()
        end
        AutoRaidMovementOwned = false
        SummonMovementOwned = false
        AutoRaidMoveBusy = false
        AutoActivateBusy = false

        UpdateToggleButton(AutoBuyButton, false, "Auto Buy: ON", "Auto Buy: OFF")
        UpdateToggleButton(AutoActivateButton, false, "Auto Activate: ON", "Auto Activate: OFF")
        UpdateToggleButton(AutoRaidButton, false, "Auto Raid: ON", "Auto Raid: OFF")
        UpdateToggleButton(AutoAwakenButton, false, "Auto Awaken: ON", "Auto Awaken: OFF")
        SetStatus("Raid automation paused for reload. Saved Auto Buy preference is preserved.")
    end

    -- UI ---------------------------------------------------------------------
    Card = UI.Create("Frame", {
        Name = "RaidChipPreparationCard",
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 577),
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

    AutoActivateButton = UI.Create("TextButton", {
        Name = "AutoActivateRaidChip",
        Position = UDim2.fromOffset(12, 425),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Auto Activate: OFF",
        TextColor3 = UI.Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    UI.AddCorner(AutoActivateButton, 5)
    UI.AddStroke(AutoActivateButton, UI.Colors.Border, 0.3)

    AutoRaidButton = UI.Create("TextButton", {
        Name = "AutoRaidInstantKill",
        Position = UDim2.fromOffset(12, 460),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Auto Raid: OFF",
        TextColor3 = UI.Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    UI.AddCorner(AutoRaidButton, 5)
    UI.AddStroke(AutoRaidButton, UI.Colors.Border, 0.3)

    AutoAwakenButton = UI.Create("TextButton", {
        Name = "AutoAwakenFruit",
        Position = UDim2.fromOffset(12, 495),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Auto Awaken: OFF",
        TextColor3 = UI.Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    UI.AddCorner(AutoAwakenButton, 5)
    UI.AddStroke(AutoAwakenButton, UI.Colors.Border, 0.3)

    StatusLabel = UI.Create("TextLabel", {
        Name = "RaidChipStatus",
        Position = UDim2.fromOffset(12, 535),
        Size = UDim2.new(1, -24, 0, 34),
        BackgroundTransparency = 1,
        Text = "Idle • Auto Buy, Auto Activate, Auto Raid, and Auto Awaken are independent controls. Advanced chip purchase is manual.",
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

    KeepConnection(AutoActivateButton.MouseButton1Click:Connect(function()
        SetAutoActivate(not AutoActivateEnabled)
    end))

    KeepConnection(AutoRaidButton.MouseButton1Click:Connect(function()
        SetAutoRaid(not AutoRaidEnabled)
    end))

    KeepConnection(AutoAwakenButton.MouseButton1Click:Connect(function()
        SetAutoAwaken(not AutoAwakenEnabled)
    end))

    -- Raid state events are primary; Main.Timer is monitored as a fallback.
    local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local RaidRemote = Remotes and Remotes:FindFirstChild("Raids")
    if RaidRemote and RaidRemote:IsA("RemoteEvent") then
        KeepConnection(RaidRemote.OnClientEvent:Connect(function(Kind)
            if not IsCurrentGeneration() then
                return
            end

            if Kind == "StartTimer" then
                RaidEventState = true
                RaidExitPending = false
                RaidExitMonitorToken = RaidExitMonitorToken + 1
                RaidFinishPosition = nil
                CacheRaidReturnPosition()
                RaidSummonPendingUntil = 0
                RaidFinishHandledAt = nil
                AutoRaidMovingToIslandIndex = nil
                AutoRaidCurrentIslandIndex = nil

                PauseAutoFarmForRaid()
                if AutoRaidEnabled then
                    SetStatus("Raid started • Auto Raid is tracking Islands 1–5.")
                elseif AutoBuyEnabled then
                    SetStatus("Raid started. Auto Buy is paused until the Raid finishes.")
                end
            elseif Kind == "Finished" then
                RaidEventState = false
                HandleRaidFinished()
            end
        end))
    end

    -- Fallback for servers/builds where the Raid RemoteEvent is not observed.
    task.spawn(function()
        local WasActive = IsRaidActive()
        while IsCurrentGeneration() do
            local Active = IsRaidActive()
            if Active then
                WasActive = true
                CacheRaidReturnPosition()
                RaidSummonPendingUntil = 0
                PauseAutoFarmForRaid()
            elseif WasActive then
                WasActive = false
                if RaidEventState == nil then
                    RaidEventState = false
                end
                HandleRaidFinished()
            end
            task.wait(0.25)
        end
    end)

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
    State.RaidAutomationEnabled = AutoRaidEnabled

    UpdateRaidButton()
    UpdateFruitButton()
    UpdateToggleButton(AutoLoadButton, AutoLoadFruit, "Auto Load: ON", "Auto Load: OFF")
    UpdateToggleButton(MaxedTradeButton, AllowMaxedTrade, "Maxed Trade: ON", "Maxed Trade: OFF")
    UpdateToggleButton(AutoBuyButton, AutoBuyEnabled, "Auto Buy: ON", "Auto Buy: OFF")
    UpdateToggleButton(AutoActivateButton, AutoActivateEnabled, "Auto Activate: ON", "Auto Activate: OFF")
    UpdateToggleButton(AutoRaidButton, AutoRaidEnabled, "Auto Raid: ON", "Auto Raid: OFF")
    UpdateToggleButton(AutoAwakenButton, AutoAwakenEnabled, "Auto Awaken: ON", "Auto Awaken: OFF")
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
        SetAutoActivate = SetAutoActivate,
        SetAutoRaid = SetAutoRaid,
        SetAutoAwaken = SetAutoAwaken,
        Stop = StopRaidPreparation,
    }
end
