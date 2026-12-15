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

    local RAID_ENEMY_MAX_DISTANCE = 1000
    local RAID_FARM_HOVER_OFFSET = 22
    local RAID_FARM_MOVE_SPEED = 220
    local RAID_INSTANT_KILL_DISTANCE = 1000
    local RAID_SPECIAL_MIN_MAX_HEALTH = 15000
    local RAID_SPECIAL_TARGET_DWELL = 0.8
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

    local TradeMaxedFruitsEnabled = false
    if type(SavedRaidSettings.TradeMaxedFruitsEnabled) == "boolean" then
        TradeMaxedFruitsEnabled = SavedRaidSettings.TradeMaxedFruitsEnabled
    else
        -- Migrate the previous Maxed Trade preference.
        TradeMaxedFruitsEnabled = SavedRaidSettings.AllowMaxedTrade == true
    end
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
    local AutoRaidCurrentIslandHadTargets = false
    local AutoRaidWaitingForSpawn = false
    local AutoRaidIslandWaitPosition = nil
    local AutoRaidHeldPosition = nil
    local AutoRaidCombatMoveBusy = false
    local AutoRaidCombatMoveEpoch = 0
    local AutoRaidCombatMovingTarget = nil
    local AutoRaidCombatMoveRetryAt = 0
    local AutoRaidSpecialTargetModel = nil
    local AutoRaidSpecialTargetReachedAt = nil
    local AutoRaidAttachToCurrentIsland = false
    local RaidSpecialFreezeStates = setmetatable({}, { __mode = "k" })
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
    local TradeMaxedFruitsButton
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
            TradeMaxedFruitsEnabled = TradeMaxedFruitsEnabled,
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
            FruitButton.Text = "No fruits selected  v"
        elseif Count == 1 then
            local Name = SelectedFruitOrder[1]
            local Data = FruitByName[Name]
            FruitButton.Text = Name .. (Data and (" • " .. FormatPrice(Data.Price)) or "") .. "  v"
        else
            FruitButton.Text = tostring(Count) .. " fruits selected  v"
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

                    if TradeMaxedFruitsEnabled and Price and Price > 0 then
                        SetStatus("Storage is full. Trading excess fruit " .. tostring(Entry.Name) .. ".")
                        return Entry.Name
                    end

                    -- Never consume a full-storage fruit unless the user enabled this option.
                    SetStatus("Storage is full for " .. tostring(StorageKey or Entry.Name)
                        .. ". Keeping that fruit and falling back to Beli.")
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

        -- Excess carried fruits are handled first. StoreFruit is attempted to
        -- preserve them; Trade Maxed Fruits only allows using one when its own
        -- storage capacity has been reached.
        local ExcessName, StoreError = StoreUnselectedCarriedFruits()
        if ExcessName == nil and StoreError then
            return nil, StoreError
        end
        if ExcessName == "__USE_CURRENCY__" then
            return nil
        end
        if type(ExcessName) == "string" then
            return ExcessName
        end

        Carried, ReadError = GetCarriedFruits()
        if not Carried then
            return nil, "Cannot re-read carried fruits: " .. tostring(ReadError)
        end

        -- Once excess fruit has been stored, use a carried fruit selected in
        -- the dropdown before loading any selected fruit from Fruit Storage.
        for _, Name in ipairs(SelectedNames) do
            if FindCarriedFruit(Name, Carried) then
                return Name
            end
        end

        if #SelectedNames == 0 then
            return nil
        end

        -- Selected fruits in storage are always eligible. Clear the dropdown selection
        -- to disable selected stored-fruit trades.
        local Counts, CountError = GetStoredFruitCounts()
        if not Counts then
            return nil, "Cannot read stored fruit counts: " .. tostring(CountError)
        end

        -- Try selected stored fruits in the user's selection order, loading only one.
        for _, Name in ipairs(SelectedNames) do
            if (Counts[Name] or 0) > 0 then
                SetStatus("Loading selected fruit " .. Name .. " from storage...")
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
            return "wait", "Raid activation or a running Raid is in progress. Auto Buy Chip is paused until it finishes."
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

        -- Prevent Auto Store from taking a fruit while Raid preparation is
        -- deciding whether to store it, trade it, or load a selected fruit.
        State.RaidFruitPreparationBusy = true
        local AutoStoreWaitUntil = os.clock() + 8
        while State.AutoStoreFruitBusy == true
            and os.clock() < AutoStoreWaitUntil
            and IsCurrentGeneration() do
            task.wait(0.1)
        end
        if State.AutoStoreFruitBusy == true then
            State.RaidFruitPreparationBusy = false
            return "wait", "Waiting for Auto Store Fruit to finish its current storage request."
        end

        local PrepareCallOk, TradeFruit, PrepareError = pcall(PrepareTradeFruit)
        State.RaidFruitPreparationBusy = false
        if not PrepareCallOk then
            return "retry", "Fruit preparation failed: " .. tostring(TradeFruit)
        end
        if PrepareError then
            if string.find(PrepareError, "LoadFruit was accepted", 1, true) then
                return "wait", PrepareError
            end
            return "retry", PrepareError
        end

        if GetChipTool() then
            return "complete", "Special Microchip is already in Backpack / Character."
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
            SetStatus("No eligible physical fruit available. Requesting the Normal chip with 100,000 Beli...")
        else
            SetStatus("Trade fruit ready: " .. TradeFruit .. ". Requesting " .. SelectedRaid .. " chip...")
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
                return "complete", "Received Special Microchip for " .. SelectedRaid .. ". Auto Buy Chip remains ON."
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

    local function SetTradeMaxedFruitsEnabled(Enabled)
        TradeMaxedFruitsEnabled = Enabled == true
        SaveRaidSettings()
        UpdateToggleButton(
            TradeMaxedFruitsButton,
            TradeMaxedFruitsEnabled,
            "Trade Maxed Fruits: ON",
            "Trade Maxed Fruits: OFF"
        )
        SetStatus(TradeMaxedFruitsEnabled
            and "Trade Maxed Fruits enabled. An unselected carried fruit is used only when its storage is full."
            or "Trade Maxed Fruits disabled. Fruits at storage capacity are kept; Auto Buy falls back to Beli.")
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
            "Auto Buy Chip: ON",
            "Auto Buy Chip: OFF"
        )

        if not AutoBuyEnabled then
            PurchasePending = false
            PendingPurchaseUsesBeli = false
            PendingFruitLoadName = nil
            AutoBuyPauseReason = nil
            if Reason then
                SetStatus(Reason)
            elseif LastStatus == "" then
                SetStatus("Auto Buy Chip is OFF.")
            end
            return
        end

        AutoBuyNextAt = 0
        local Token = AutoBuyToken
        SetStatus(Reason or "Auto Buy Chip ON. It will buy only while no Special Microchip is held.")

        task.spawn(function()
            while AutoBuyEnabled
                and AutoBuyToken == Token
                and IsCurrentGeneration() do

                if GetChipTool() then
                    PurchasePending = false
                    PendingPurchaseUsesBeli = false
                    if AutoBuyPauseReason ~= "chip" then
                        SetStatus("Special Microchip is in Backpack / Character. Auto Buy Chip stays ON and waits until it is used.")
                    end
                    AutoBuyPauseReason = "chip"
                    AutoBuyNextAt = os.clock() + 1

                elseif IsRaidActive() or RaidExitPending or RaidSummonPendingUntil > os.clock() or AutoActivateBusy then
                    if AutoBuyPauseReason ~= "raid" then
                        SetStatus("Raid activation / Raid in progress • Auto Buy Chip is paused; no extra chip will be purchased.")
                    end
                    AutoBuyPauseReason = "raid"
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

        -- Keep all streamed Raid markers, including the next island before its
        -- NPC wave exists. The wave is proximity-spawned, so target discovery
        -- must not decide whether the player should travel to that island.
        for _, Marker in ipairs(Locations:GetChildren()) do
            local Index = tonumber(Marker.Name:match("^Island ([1-5])$"))
            local Position = Index and GetWorldPosition(Marker)
            if Position then
                Markers[#Markers + 1] = {
                    Instance = Marker,
                    Index = Index,
                    Name = Marker.Name,
                    Position = Position,
                    Distance = (Position - Root.Position).Magnitude,
                }
            end
        end

        -- The Raid advances sequentially from Island 1 through Island 5.
        table.sort(Markers, function(A, B)
            return A.Index < B.Index
        end)
        return Markers
    end

    local function GetRaidEnemySnapshot(OriginPosition)
        if not EnemyFolder or not EnemyFolder.Parent then
            EnemyFolder = Workspace:FindFirstChild("Enemies")
        end

        local Root = Movement and Movement.GetRoot and Movement.GetRoot()
        if not Root then
            return {}
        end

        local Origin = typeof(OriginPosition) == "Vector3" and OriginPosition or Root.Position
        local Targets = {}
        -- Search around the active island marker, not around a high waiting point.
        -- The player is then moved directly to an actual living target when needed.
        for _, Model in ipairs(EnemyFolder and EnemyFolder:GetChildren() or {}) do
            if Model:IsA("Model") then
                local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                local EnemyRoot = Model:FindFirstChild("HumanoidRootPart")
                    or Model.PrimaryPart

                local FreezeState = RaidSpecialFreezeStates[Model]
                local IsTrackedSpecial = FreezeState ~= nil
                    and FreezeState.Humanoid == Humanoid
                if Humanoid and (Humanoid.Health > 0 or IsTrackedSpecial)
                    and EnemyRoot and EnemyRoot:IsA("BasePart")
                    and (EnemyRoot.Position - Origin).Magnitude <= RAID_ENEMY_MAX_DISTANCE then
                    local PlayerOffset = EnemyRoot.Position - Root.Position
                    Targets[#Targets + 1] = {
                        Model = Model,
                        Humanoid = Humanoid,
                        Root = EnemyRoot,
                        DistanceSquared = PlayerOffset:Dot(PlayerOffset),
                    }
                end
            end
        end

        return Targets
    end

    -- Raid has exactly two combat groups: Tanky/Boss (local Instant Kill)
    -- and every other Raid mob (normal server-validated FastAttack).
    local function IsRaidInstantKillTarget(Target)
        local Model = Target and Target.Model
        local Humanoid = Target and Target.Humanoid
        if not Model or not Humanoid then
            return false
        end

        local Name = string.lower(tostring(Model.Name or ""))
        if Name:match("^tanky%s+") or Name:find("boss", 1, true)
            or Name:find("master", 1, true) then
            return true
        end

        local MaxHealth = tonumber(Humanoid.MaxHealth)
        return MaxHealth ~= nil and MaxHealth >= RAID_SPECIAL_MIN_MAX_HEALTH
    end

    -- Freeze attempts are local to this client. They immobilize the streamed
    -- model for local presentation/target handling, but do not make the server
    -- accept a kill or replicate Humanoid.Health.
    local function FreezeRaidInstantKillTarget(Target)
        local Model = Target and Target.Model
        local Humanoid = Target and Target.Humanoid
        local Root = Target and Target.Root
        if not Model or not Humanoid or not Root
            or not Humanoid.Parent or not Root.Parent then
            return false
        end

        local FreezeState = RaidSpecialFreezeStates[Model]
        if not FreezeState
            or FreezeState.Humanoid ~= Humanoid
            or FreezeState.Root ~= Root then
            FreezeState = {
                Humanoid = Humanoid,
                Root = Root,
                Health = Humanoid.Health,
                WalkSpeed = Humanoid.WalkSpeed,
                JumpPower = Humanoid.JumpPower,
                JumpHeight = Humanoid.JumpHeight,
                AutoRotate = Humanoid.AutoRotate,
                PlatformStand = Humanoid.PlatformStand,
                Anchored = Root.Anchored,
                FreezeStartedAt = os.clock(),
                FreezeConfirmed = false,
            }
            RaidSpecialFreezeStates[Model] = FreezeState
        end

        -- Confirm that the local lock survived at least one worker interval
        -- before attempting the local Health write.
        local FrozenBeforeRefresh = Root.Anchored == true
            and Humanoid.WalkSpeed == 0
            and Humanoid.JumpPower == 0
            and Humanoid.JumpHeight == 0
            and Humanoid.PlatformStand == true
        if not FreezeState.FreezeConfirmed
            and FrozenBeforeRefresh
            and os.clock() - FreezeState.FreezeStartedAt >= RAID_WORK_INTERVAL then
            FreezeState.FreezeConfirmed = true
        end

        pcall(function()
            Humanoid.WalkSpeed = 0
            Humanoid.JumpPower = 0
            Humanoid.JumpHeight = 0
            Humanoid.AutoRotate = false
            Humanoid.PlatformStand = true
            Humanoid.Sit = false
            Root.AssemblyLinearVelocity = Vector3.zero
            Root.AssemblyAngularVelocity = Vector3.zero
            Root.Anchored = true
        end)
        return FreezeState.FreezeConfirmed == true
    end

    local function RestoreRaidSpecialTargets()
        for Model, FreezeState in pairs(RaidSpecialFreezeStates) do
            if Model and Model.Parent == EnemyFolder then
                local Humanoid = FreezeState.Humanoid
                local Root = FreezeState.Root
                if Humanoid and Humanoid.Parent then
                    pcall(function()
                        Humanoid.WalkSpeed = FreezeState.WalkSpeed
                        Humanoid.JumpPower = FreezeState.JumpPower
                        Humanoid.JumpHeight = FreezeState.JumpHeight
                        Humanoid.AutoRotate = FreezeState.AutoRotate
                        Humanoid.PlatformStand = FreezeState.PlatformStand
                        if Humanoid.Health <= 0 then
                            Humanoid.Health = math.max(1, tonumber(FreezeState.Health) or 1)
                        end
                    end)
                end
                if Root and Root.Parent then
                    pcall(function()
                        Root.Anchored = FreezeState.Anchored
                    end)
                end
            end
            RaidSpecialFreezeStates[Model] = nil
        end
        AutoRaidSpecialTargetModel = nil
        AutoRaidSpecialTargetReachedAt = nil
    end

    local function SelectNextRaidSpecialTarget(Targets, Root)
        if #Targets == 0 then
            AutoRaidSpecialTargetModel = nil
            AutoRaidSpecialTargetReachedAt = nil
            return nil
        end

        table.sort(Targets, function(A, B)
            return A.DistanceSquared < B.DistanceSquared
        end)

        local CurrentIndex = nil
        for Index, Target in ipairs(Targets) do
            if Target.Model == AutoRaidSpecialTargetModel then
                CurrentIndex = Index
                break
            end
        end

        if not CurrentIndex then
            AutoRaidSpecialTargetModel = Targets[1].Model
            AutoRaidSpecialTargetReachedAt = nil
            return Targets[1]
        end

        local CurrentTarget = Targets[CurrentIndex]
        local HoverPosition = Vector3.new(
            CurrentTarget.Root.Position.X,
            CurrentTarget.Root.Position.Y + RAID_FARM_HOVER_OFFSET,
            CurrentTarget.Root.Position.Z
        )
        if (Root.Position - HoverPosition).Magnitude <= 14 then
            if not AutoRaidSpecialTargetReachedAt then
                AutoRaidSpecialTargetReachedAt = os.clock()
            elseif #Targets > 1
                and os.clock() - AutoRaidSpecialTargetReachedAt >= RAID_SPECIAL_TARGET_DWELL then
                local NextIndex = (CurrentIndex % #Targets) + 1
                AutoRaidSpecialTargetModel = Targets[NextIndex].Model
                AutoRaidSpecialTargetReachedAt = nil
                return Targets[NextIndex]
            end
        else
            AutoRaidSpecialTargetReachedAt = nil
        end

        return CurrentTarget
    end

    local function SetRaidNormalAttack(Enabled)
        local ShouldEnable = Enabled == true
        if State.RaidNormalAttackEnabled == ShouldEnable then
            return
        end

        if type(State.SetRaidNormalAttackEnabled) == "function" then
            State.SetRaidNormalAttackEnabled(ShouldEnable)
        else
            State.RaidNormalAttackEnabled = ShouldEnable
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

    local function StartRaidCombat()
        if not AutoRaidEnabled or not IsRaidActive() then
            return false
        end

        if not EquipRaidFarmWeapon() then
            SetRaidNormalAttack(false)
            return false
        end

        -- Enable once at Raid entry. FastAttack independently picks every normal
        -- Raid mob in range; movement/wave scans do not toggle this worker.
        SetRaidNormalAttack(true)
        return true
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

        -- The chip purchase itself is a remote request and needs no NPC travel.
        -- If the summon ClickDetector is already streamed, skip the extra
        -- staging tween and go directly to the actual button.
        local ExistingDetector, ExistingButtonPosition, ExistingButtonPart = GetSummonClickDetector()
        if ExistingDetector then
            return true, {
                Name = Approach.Name,
                Detector = ExistingDetector,
                ButtonPosition = ExistingButtonPosition,
                ButtonPart = ExistingButtonPart,
            }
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
        if AutoActivateBusy
            or IsRaidActive()
            or RaidSummonPendingUntil > os.clock()
            or os.clock() < AutoActivateNextAt then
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

                -- Prefer an already-streamed ClickDetector and travel straight to
                -- the button. The area waypoint is only a streaming fallback.
                local ReachedArea, ApproachOrError = MoveToRaidSummonArea(Token)
                if not ReachedArea then
                    return false, ApproachOrError
                end

                local Detector = ApproachOrError.Detector
                local ButtonPosition = ApproachOrError.ButtonPosition
                local ButtonPart = ApproachOrError.ButtonPart
                if not Detector then
                    local DetectorError
                    Detector, ButtonPosition, ButtonPart, DetectorError =
                        WaitForSummonClickDetector(Token, ApproachOrError)
                    if not Detector then
                        return false, DetectorError
                    end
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

        if IsRaidActive() and not AutoRaidEnabled then
            -- Auto Raid is OFF: remove any summon/hover constraint and return
            -- control/normal gravity to the player while Auto Farm stays paused.
            if Movement and type(Movement.Stop) == "function" then
                Movement.Stop()
            end
            if Movement and type(Movement.SetAutoFarmFlight) == "function" then
                Movement.SetAutoFarmFlight(false)
            end
            RaidFlightHoldCaptured = false
        elseif Movement and type(Movement.SetAutoFarmFlight) == "function" then
            -- Keep anti-gravity only while Auto Raid or the summon approach owns flight.
            Movement.SetAutoFarmFlight(true)
        end
    end

    RestoreAutoFarmAfterRaid = function()
        if RaidExitPending then
            -- Finished is sent before the character's return teleport; do not
            -- clear the previous Auto Farm state or release flight yet.
            return false
        end

        if Movement and type(Movement.SetRaidFlightStabilization) == "function" then
            Movement.SetRaidFlightStabilization(false)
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

        -- Always cancel the active tween and destroy AlignPosition. In particular,
        -- toggling Auto Raid OFF must never pin the player to a mid-air position.
        if Movement and type(Movement.Stop) == "function" then
            Movement.Stop()
        end

        AutoRaidMovementOwned = false
        AutoRaidMoveBusy = false
        AutoRaidMovingToIslandIndex = nil
        AutoRaidCurrentIslandIndex = nil
        AutoRaidCurrentIslandHadTargets = false
        AutoRaidWaitingForSpawn = false
        AutoRaidIslandWaitPosition = nil
        AutoRaidHeldPosition = nil
        AutoRaidMoveRetryAt = 0
        AutoRaidAttachToCurrentIsland = false
        RestoreRaidSpecialTargets()
        RaidFlightHoldCaptured = false

        if RaidExitPending then
            -- The completion teleport is still pending: keep anti-gravity, but
            -- do not attach an AlignPosition that could fight the server CFrame.
            if Movement and type(Movement.SetAutoFarmFlight) == "function" then
                Movement.SetAutoFarmFlight(true)
            end
        else
            -- Auto Raid OFF during a live Raid means manual character control:
            -- release both the hover constraint and the Raid-only anti-gravity.
            if Movement and type(Movement.SetRaidFlightStabilization) == "function" then
                Movement.SetRaidFlightStabilization(false)
            end
            if Movement and type(Movement.SetAutoFarmFlight) == "function" then
                Movement.SetAutoFarmFlight(false)
            end
        end
    end

    local function HoldRaidPosition(Position)
        local Root = Movement and Movement.GetRoot and Movement.GetRoot()
        if not Root or not Movement or type(Movement.HoldPosition) ~= "function" then
            return false
        end

        if typeof(Position) == "Vector3" then
            if not AutoRaidHeldPosition
                or (AutoRaidHeldPosition - Position).Magnitude > 0.05 then
                AutoRaidHeldPosition = Position
            end
        elseif not AutoRaidHeldPosition then
            -- Capture once. Re-reading Root.Position every worker tick makes the
            -- AlignPosition target chase physics/network corrections and can pulse.
            AutoRaidHeldPosition = Root.Position
        end

        return Movement.HoldPosition(AutoRaidHeldPosition)
    end

    local function HoldRaidCurrentPosition()
        return HoldRaidPosition(nil)
    end

    local function StopAutoRaidIslandMovement()
        local WasBusy = AutoRaidMoveBusy
        AutoRaidMoveEpoch = AutoRaidMoveEpoch + 1
        AutoRaidMoveBusy = false
        AutoRaidMovingToIslandIndex = nil
        AutoRaidMoveRetryAt = 0

        if WasBusy and Movement and type(Movement.Stop) == "function" then
            Movement.Stop()
        end
    end

    local function MoveToRaidIslandMarker(Marker, Token)
        if not Marker or not Movement or type(Movement.MoveTo) ~= "function" then
            return false
        end

        if AutoRaidMoveBusy then
            if AutoRaidMovingToIslandIndex == Marker.Index then
                SetStatus("Auto Raid • moving to " .. Marker.Name .. " to trigger its wave.")
                return true
            end
            StopAutoRaidIslandMovement()
        end

        if os.clock() < AutoRaidMoveRetryAt then
            HoldRaidCurrentPosition()
            SetStatus("Auto Raid • waiting to retry movement to " .. Marker.Name .. ".")
            return false
        end

        local Destination = Marker.Position + Vector3.new(0, RAID_FARM_HOVER_OFFSET, 0)
        AutoRaidMoveEpoch = AutoRaidMoveEpoch + 1
        local MoveEpoch = AutoRaidMoveEpoch
        AutoRaidMoveBusy = true
        AutoRaidMovementOwned = true
        AutoRaidMovingToIslandIndex = Marker.Index
        AutoRaidHeldPosition = nil
        AutoRaidIslandWaitPosition = nil
        SetStatus("Auto Raid • moving to " .. Marker.Name .. " so its enemies can spawn.")

        task.spawn(function()
            local CallOk, Moved, MoveError = pcall(function()
                return Movement.MoveTo(Destination, RAID_FARM_MOVE_SPEED, true)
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
                AutoRaidCurrentIslandIndex = Marker.Index
                AutoRaidCurrentIslandHadTargets = false
                AutoRaidWaitingForSpawn = true
                AutoRaidIslandWaitPosition = Destination
                AutoRaidHeldPosition = Destination
                AutoRaidMoveRetryAt = 0
                Movement.HoldPosition(Destination)
                SetStatus("Auto Raid • at " .. Marker.Name .. " • holding still while its wave spawns.")
            else
                AutoRaidMoveRetryAt = os.clock() + 1.5
                AutoRaidHeldPosition = nil
                HoldRaidCurrentPosition()
                SetStatus("Auto Raid island movement failed: "
                    .. tostring(CallOk and MoveError or Moved), true)
            end
        end)

        return true
    end

    local function RunAutoRaidStep(Token)
        if not AutoRaidEnabled
            or AutoRaidToken ~= Token
            or not IsCurrentGeneration()
            or not IsRaidActive() then
            return
        end

        local Root = Movement and Movement.GetRoot and Movement.GetRoot()
        if not Root then
            SetStatus("Auto Raid • character root is unavailable.", true)
            return
        end

        -- Equip as soon as the Raid is detected. The FastAttack worker remains
        -- enabled independently while moving, waiting for waves, and fighting.
        if not EquipRaidFarmWeapon() then
            SetRaidNormalAttack(false)
            StopRaidCombatMovement()
            if AutoRaidMoveBusy then
                StopAutoRaidIslandMovement()
            end
            HoldRaidCurrentPosition()
            SetStatus("Auto Raid • waiting for the selected Auto Farm weapon ("
                .. tostring(Context.Config.FarmWeapon or "Melee") .. ").")
            return
        end
        SetRaidNormalAttack(true)

        local Markers = GetRaidIslandMarkers()
        local CurrentMarker = nil
        local Targets = {}

        -- When Auto Raid is enabled after the Raid has already started, attach
        -- to the marker nearest the player's current position instead of
        -- unconditionally restarting at Island 1.
        if AutoRaidAttachToCurrentIsland then
            local NearestMarker = nil
            local ActiveMarker = nil
            local ActiveMarkerTargets = nil
            for _, Marker in ipairs(Markers) do
                if not NearestMarker or Marker.Distance < NearestMarker.Distance then
                    NearestMarker = Marker
                end

                -- A live wave is stronger evidence of the current Raid stage
                -- than proximity alone (the player may have respawned elsewhere).
                local MarkerTargets = GetRaidEnemySnapshot(Marker.Position)
                if #MarkerTargets > 0
                    and (not ActiveMarkerTargets
                        or #MarkerTargets > #ActiveMarkerTargets
                        or (#MarkerTargets == #ActiveMarkerTargets
                            and Marker.Distance < ActiveMarker.Distance)) then
                    ActiveMarker = Marker
                    ActiveMarkerTargets = MarkerTargets
                end
            end
            NearestMarker = ActiveMarker or NearestMarker

            if not NearestMarker then
                HoldRaidCurrentPosition()
                SetStatus("Auto Raid • waiting for the current island markers to stream in.")
                return
            end

            AutoRaidAttachToCurrentIsland = false
            AutoRaidCurrentIslandIndex = NearestMarker.Index
            local ExistingTargets = ActiveMarker == NearestMarker
                and ActiveMarkerTargets
                or GetRaidEnemySnapshot(NearestMarker.Position)
            AutoRaidCurrentIslandHadTargets = #ExistingTargets > 0
            AutoRaidWaitingForSpawn = false
            AutoRaidIslandWaitPosition = nil
            AutoRaidHeldPosition = nil

            if #ExistingTargets == 0 then
                local StagePosition = NearestMarker.Position
                    + Vector3.new(0, RAID_FARM_HOVER_OFFSET, 0)
                if (Root.Position - StagePosition).Magnitude > 14 then
                    MoveToRaidIslandMarker(NearestMarker, Token)
                else
                    AutoRaidWaitingForSpawn = true
                    AutoRaidIslandWaitPosition = StagePosition
                    HoldRaidPosition(StagePosition)
                end
                SetStatus("Auto Raid • resumed at nearest marker "
                    .. NearestMarker.Name .. " • waiting for its wave.")
                return
            end
        end

        if AutoRaidCurrentIslandIndex ~= nil then
            for _, Marker in ipairs(Markers) do
                if Marker.Index == AutoRaidCurrentIslandIndex then
                    CurrentMarker = Marker
                    break
                end
            end
        end

        -- Only inspect the current stage. Do not skip an empty Island 2 just
        -- because another marker happens to contain an NPC; the next stage must
        -- first be entered so its proximity-triggered wave can spawn.
        if CurrentMarker then
            Targets = GetRaidEnemySnapshot(CurrentMarker.Position)
        end

        if not CurrentMarker or #Targets == 0 then
            StopRaidCombatMovement()

            if AutoRaidWaitingForSpawn then
                HoldRaidPosition(AutoRaidIslandWaitPosition)
                SetStatus("Auto Raid • Island " .. tostring(AutoRaidCurrentIslandIndex)
                    .. " • waiting for its enemies to spawn.")
                return
            end

            local NextMarker = nil
            local NextIndex = 1
            if AutoRaidCurrentIslandIndex == nil then
                -- Start on Island 1 (or the first streamed Raid marker).
                NextMarker = Markers[1]
                NextIndex = NextMarker and NextMarker.Index or 1
            elseif AutoRaidCurrentIslandHadTargets then
                -- The wave on the current island has disappeared. Travel to the
                -- next numbered marker even while its NPC folder is still empty.
                NextIndex = AutoRaidCurrentIslandIndex + 1
                for _, Marker in ipairs(Markers) do
                    if Marker.Index == NextIndex then
                        NextMarker = Marker
                        break
                    end
                end
            else
                -- Defensive recovery when the current marker is known but staging
                -- has not yet been completed (e.g. a streamed marker was replaced).
                NextIndex = AutoRaidCurrentIslandIndex or 1
                for _, Marker in ipairs(Markers) do
                    if Marker.Index == NextIndex then
                        NextMarker = Marker
                        break
                    end
                end
                if NextMarker then
                    AutoRaidWaitingForSpawn = true
                    AutoRaidIslandWaitPosition = NextMarker.Position
                        + Vector3.new(0, RAID_FARM_HOVER_OFFSET, 0)
                    HoldRaidPosition(AutoRaidIslandWaitPosition)
                    SetStatus("Auto Raid • " .. NextMarker.Name .. " • waiting for its enemies to spawn.")
                    return
                end
            end

            if AutoRaidMoveBusy then
                SetStatus("Auto Raid • moving to Island "
                    .. tostring(AutoRaidMovingToIslandIndex or NextIndex)
                    .. " so its wave can spawn.")
                return
            end

            if NextMarker then
                MoveToRaidIslandMarker(NextMarker, Token)
            elseif NextIndex <= 5 then
                HoldRaidCurrentPosition()
                SetStatus("Auto Raid • waiting for the Island "
                    .. tostring(NextIndex) .. " marker to stream in.")
            else
                HoldRaidCurrentPosition()
                SetStatus("Auto Raid • all five islands cleared; holding for Raid completion.")
            end
            return
        end

        -- The current island has a live wave. Mark it as entered before combat so
        -- that only its next numbered stage can be selected after it is cleared.
        AutoRaidWaitingForSpawn = false
        AutoRaidCurrentIslandHadTargets = true
        AutoRaidIslandWaitPosition = nil

        local RegularTargets = {}
        local DistantInstantTargets = {}
        local InstantKillAttempts = 0

        for _, Target in ipairs(Targets) do
            local Model = Target.Model
            local Humanoid = Target.Humanoid
            local EnemyRoot = Target.Root

            local FreezeState = RaidSpecialFreezeStates[Model]
            local IsTrackedSpecial = FreezeState ~= nil
                and FreezeState.Humanoid == Humanoid
            if Model.Parent == EnemyFolder
                and Humanoid.Parent
                and (Humanoid.Health > 0 or IsTrackedSpecial)
                and EnemyRoot and EnemyRoot.Parent then
                local Offset = EnemyRoot.Position - Root.Position
                Target.DistanceSquared = Offset:Dot(Offset)

                if IsRaidInstantKillTarget(Target) then
                    -- Freeze a special mob immediately when first observed, then
                    -- retry the local Health write on every Raid worker pass.
                    local FreezeConfirmed = FreezeRaidInstantKillTarget(Target)
                    if FreezeConfirmed and Offset.Magnitude <= RAID_INSTANT_KILL_DISTANCE then
                        local Ok = pcall(function()
                            Humanoid.Health = 0
                        end)
                        if Ok then
                            InstantKillAttempts = InstantKillAttempts + 1
                        end
                    end
                    -- Keep every special target in the movement rotation. This
                    -- lets the player visit the next one when normal mobs are gone.
                    DistantInstantTargets[#DistantInstantTargets + 1] = Target
                else
                    RegularTargets[#RegularTargets + 1] = Target
                end
            end
        end

        -- Prioritize a normal mob whenever one exists so the continuous hit
        -- batch and Bring can work while nearby Tanky/Boss targets are cleared.
        local MovementTargets = #RegularTargets > 0 and RegularTargets or DistantInstantTargets
        if #MovementTargets == 0 then
            StopRaidCombatMovement()
            HoldRaidCurrentPosition()
            SetStatus("Auto Raid • " .. CurrentMarker.Name
                .. " • no living targets; holding the last position. Instant Kill: "
                .. tostring(InstantKillAttempts) .. ".")
            return
        end

        local Target
        if #RegularTargets > 0 then
            table.sort(MovementTargets, function(A, B)
                return A.DistanceSquared < B.DistanceSquared
            end)
            Target = MovementTargets[1]
            AutoRaidSpecialTargetModel = nil
            AutoRaidSpecialTargetReachedAt = nil
        else
            -- With no normal mobs left, orbit the special group in sequence.
            -- Each target is revisited for repeated Instant Kill attempts before
            -- moving on to the next one.
            Target = SelectNextRaidSpecialTarget(MovementTargets, Root)
        end
        if not Target then
            HoldRaidCurrentPosition()
            return
        end
        local Model = Target.Model
        local EnemyRoot = Target.Root
        if AutoRaidCombatMoveBusy and AutoRaidCombatMovingTarget ~= Model then
            StopRaidCombatMovement()
        end

        if AutoRaidCombatMoveBusy then
            SetStatus("Auto Raid • moving to " .. Model.Name .. ".")
            return
        end

        local HoverPosition = Vector3.new(
            EnemyRoot.Position.X,
            EnemyRoot.Position.Y + RAID_FARM_HOVER_OFFSET,
            EnemyRoot.Position.Z
        )

        -- Check full 3D distance: horizontal-only checks left the character
        -- at the old high island altitude, outside the server's effective range.
        if (Root.Position - HoverPosition).Magnitude > 14 then
            if os.clock() >= AutoRaidCombatMoveRetryAt then
                AutoRaidCombatMoveBusy = true
                AutoRaidCombatMovingTarget = Model
                AutoRaidMovementOwned = true
                AutoRaidHeldPosition = HoverPosition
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
                            AutoRaidHeldPosition = HoverPosition
                            Movement.HoldPosition(HoverPosition)
                        end
                        AutoRaidCombatMoveRetryAt = 0
                    else
                        AutoRaidCombatMoveRetryAt = os.clock() + 1.5
                        AutoRaidHeldPosition = nil
                        HoldRaidCurrentPosition()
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
        AutoRaidHeldPosition = HoverPosition
        if Movement and type(Movement.HoldPosition) == "function" then
            Movement.HoldPosition(HoverPosition)
        end

        if #RegularTargets > 0
            and Context.Config.AutoFarmBringEnabled == true
            and Bring
            and type(Bring.Bring) == "function" then
            -- nil selects the shared Raid-normal group, including different
            -- mob names, while excluding Tanky/Boss targets.
            Bring.Bring(
                nil,
                Model,
                Context.Config.FarmBringDistance or 200,
                9,
                Context.Config.AttackRange or 60
            )
        end

        SetStatus("Auto Raid • " .. CurrentMarker.Name
            .. " • normal mobs in FastAttack range: " .. tostring(#RegularTargets)
            .. " • Instant Kill attempted: " .. tostring(InstantKillAttempts) .. ".")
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
            AutoRaidAttachToCurrentIsland = false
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
        AutoRaidCurrentIslandHadTargets = false
        AutoRaidWaitingForSpawn = false
        AutoRaidIslandWaitPosition = nil
        AutoRaidHeldPosition = nil
        AutoRaidMoveBusy = false
        AutoRaidMoveRetryAt = 0
        AutoRaidSpecialTargetModel = nil
        AutoRaidSpecialTargetReachedAt = nil
        AutoRaidAttachToCurrentIsland = IsRaidActive()
        RaidFlightHoldCaptured = false
        if IsRaidActive() then
            PauseAutoFarmForRaid()
            StartRaidCombat()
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
        if Movement and type(Movement.SetRaidFlightStabilization) == "function" then
            -- Zero drift without pinning CFrame, so the server can still teleport us.
            Movement.SetRaidFlightStabilization(true)
        end

        SetStatus("Raid finished • holding still until the return teleport is detected.")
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
                SetStatus("Raid finished • Auto Buy Chip is ready to prepare the next chip.")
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
        AutoRaidMoveEpoch = AutoRaidMoveEpoch + 1
        AutoRaidMoveBusy = false
        AutoRaidMovingToIslandIndex = nil
        AutoRaidCurrentIslandIndex = nil
        AutoRaidCurrentIslandHadTargets = false
        AutoRaidWaitingForSpawn = false
        AutoRaidIslandWaitPosition = nil
        AutoRaidHeldPosition = nil
        AutoRaidAttachToCurrentIsland = false
        RestoreRaidSpecialTargets()
        State.RaidFruitPreparationBusy = false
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
        if Movement and type(Movement.SetRaidFlightStabilization) == "function" then
            Movement.SetRaidFlightStabilization(false)
        end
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

        UpdateToggleButton(AutoBuyButton, false, "Auto Buy Chip: ON", "Auto Buy Chip: OFF")
        UpdateToggleButton(AutoActivateButton, false, "Auto Activate: ON", "Auto Activate: OFF")
        UpdateToggleButton(AutoRaidButton, false, "Auto Raid: ON", "Auto Raid: OFF")
        UpdateToggleButton(AutoAwakenButton, false, "Auto Awaken: ON", "Auto Awaken: OFF")
        SetStatus("Raid automation paused for reload. Saved Auto Buy preference is preserved.")
    end

    -- UI ---------------------------------------------------------------------
    Card = UI.Create("Frame", {
        Name = "RaidChipPreparationCard",
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 344),
        BackgroundColor3 = UI.Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    UI.AddCorner(Card, 6)
    UI.AddStroke(Card, UI.Colors.Border, 0.35)

    UI.Create("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -24, 0, 14),
        BackgroundTransparency = 1,
        Text = "Select Raid Type",
        TextColor3 = UI.Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    RaidButton = UI.Create("TextButton", {
        Name = "RaidTypeDropdown",
        Position = UDim2.fromOffset(12, 25),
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
        Position = UDim2.fromOffset(12, 62),
        Size = UDim2.new(1, -24, 0, 14),
        BackgroundTransparency = 1,
        Text = "Select Fruits to Buy Chip",
        TextColor3 = UI.Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    FruitButton = UI.Create("TextButton", {
        Name = "TradeFruitDropdown",
        Position = UDim2.fromOffset(12, 79),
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

    -- Popups float over the controls below instead of reserving layout space.
    RaidPopup = CreatePopup("RaidTypeOptions", 58)
    FruitPopup = CreatePopup("TradeFruitOptions", 112)

    TradeMaxedFruitsButton = UI.Create("TextButton", {
        Name = "TradeMaxedFruits",
        Position = UDim2.fromOffset(12, 114),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Trade Maxed Fruits: OFF",
        TextColor3 = UI.Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    UI.AddCorner(TradeMaxedFruitsButton, 5)
    UI.AddStroke(TradeMaxedFruitsButton, UI.Colors.Border, 0.3)

    AutoBuyButton = UI.Create("TextButton", {
        Name = "AutoBuyOneChip",
        Position = UDim2.fromOffset(12, 149),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Auto Buy Chip: OFF",
        TextColor3 = UI.Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    UI.AddCorner(AutoBuyButton, 5)
    UI.AddStroke(AutoBuyButton, UI.Colors.Border, 0.3)

    AutoActivateButton = UI.Create("TextButton", {
        Name = "AutoActivateRaidChip",
        Position = UDim2.fromOffset(12, 184),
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
        Position = UDim2.fromOffset(12, 219),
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
        Position = UDim2.fromOffset(12, 254),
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
        Position = UDim2.fromOffset(12, 292),
        Size = UDim2.new(1, -24, 0, 42),
        BackgroundTransparency = 1,
        Text = "Idle • Auto Buy Chip, Auto Activate, Auto Raid, and Auto Awaken are independent controls. Advanced chip purchase is manual.",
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
            SetStatus(tostring(GetSelectedFruitCount()) .. " fruit(s) selected.")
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
            SetStatus("Fruit selection cleared. Auto Buy Chip will use Trade Maxed Fruits if enabled, otherwise Beli.")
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

    KeepConnection(TradeMaxedFruitsButton.MouseButton1Click:Connect(function()
        SetTradeMaxedFruitsEnabled(not TradeMaxedFruitsEnabled)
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
                if Movement and type(Movement.SetRaidFlightStabilization) == "function" then
                    Movement.SetRaidFlightStabilization(false)
                end
                RaidExitMonitorToken = RaidExitMonitorToken + 1
                RaidFinishPosition = nil
                CacheRaidReturnPosition()
                RaidSummonPendingUntil = 0
                RaidFinishHandledAt = nil
                AutoRaidMoveEpoch = AutoRaidMoveEpoch + 1
                AutoRaidMoveBusy = false
                AutoRaidMovingToIslandIndex = nil
                AutoRaidCurrentIslandIndex = nil
                AutoRaidCurrentIslandHadTargets = false
                AutoRaidWaitingForSpawn = false
                AutoRaidIslandWaitPosition = nil
                AutoRaidHeldPosition = nil

                PauseAutoFarmForRaid()
                if AutoRaidEnabled then
                    StartRaidCombat()
                    SetStatus("Raid started • weapon equipped; continuous FastAttack is active.")
                elseif AutoBuyEnabled then
                    SetStatus("Raid started. Auto Buy Chip is paused until the Raid finishes.")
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
                        SetStatus("Special Microchip received. Auto Buy Chip remains ON and waits until it is used.")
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
    
    UpdateToggleButton(TradeMaxedFruitsButton, TradeMaxedFruitsEnabled, "Trade Maxed Fruits: ON", "Trade Maxed Fruits: OFF")
    UpdateToggleButton(AutoBuyButton, AutoBuyEnabled, "Auto Buy Chip: ON", "Auto Buy Chip: OFF")
    UpdateToggleButton(AutoActivateButton, AutoActivateEnabled, "Auto Activate: ON", "Auto Activate: OFF")
    UpdateToggleButton(AutoRaidButton, AutoRaidEnabled, "Auto Raid: ON", "Auto Raid: OFF")
    UpdateToggleButton(AutoAwakenButton, AutoAwakenEnabled, "Auto Awaken: ON", "Auto Awaken: OFF")
    RefreshRaidPopup()
    RefreshFruitPopup()

    if AutoBuyEnabled then
        SetAutoBuy(true, "Auto Buy Chip restored from saved settings. Waiting for a chip-free state.", false)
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
        SetTradeMaxedFruitsEnabled = SetTradeMaxedFruitsEnabled,
        GetSelectedRaid = function() return SelectedRaid end,
        GetSelectedFruit = function() return SelectedFruitOrder[1] end,
        GetSelectedFruits = function() return GetSelectedFruitNames() end,
        SetAutoActivate = SetAutoActivate,
        SetAutoRaid = SetAutoRaid,
        SetAutoAwaken = SetAutoAwaken,
        Stop = StopRaidPreparation,
    }
end
