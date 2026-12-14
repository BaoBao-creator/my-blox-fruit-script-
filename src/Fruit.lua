-- Blox Fruits | Zioles Gacha and Fruit Storage
-- Storage uses verified StoreFruit/LoadFruit payloads and ItemReplicationService inventory reads.

return function(Context)
    local LocalPlayer = Context.LocalPlayer
    local ReplicatedStorage = Context.ReplicatedStorage or game:GetService("ReplicatedStorage")
    local State = Context.State
    local Generation = Context.Generation

    local UI = Context.UI
    local Create = UI.Create
    local AddCorner = UI.AddCorner
    local AddStroke = UI.AddStroke
    local Colors = UI.Colors
    local Page = UI.FruitPage

    local GACHA_COOLDOWN = 2 * 60 * 60
    local RETRY_COOLDOWN = 60
    local AutoRandomEnabled = false
    local WorkerToken = 0
    local NextRollAt = 0
    local IsRequesting = false

    local Card = Create("Frame", {
        Name = "ZiolesGachaCard",
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 164),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(Card, 6)
    AddStroke(Card, Colors.Border, 0.35)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 9),
        Size = UDim2.new(1, -24, 0, 20),
        BackgroundTransparency = 1,
        Text = "Zioles Random Fruit",
        TextColor3 = Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 31),
        Size = UDim2.new(1, -24, 0, 18),
        BackgroundTransparency = 1,
        Text = "Level 50+  |  Costs Beli  |  2-hour server cooldown",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    local RollButton = Create("TextButton", {
        Name = "RollOnce",
        Position = UDim2.fromOffset(12, 61),
        Size = UDim2.fromOffset(132, 32),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Random once",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    AddCorner(RollButton, 5)
    AddStroke(RollButton, Colors.Border, 0.3)

    local AutoButton = Create("TextButton", {
        Name = "AutoRandomFruit",
        Position = UDim2.new(1, -142, 0, 61),
        Size = UDim2.fromOffset(130, 32),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Auto: OFF",
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    AddCorner(AutoButton, 5)
    AddStroke(AutoButton, Colors.Border, 0.3)

    local StatusLabel = Create("TextLabel", {
        Name = "GachaStatus",
        Position = UDim2.fromOffset(12, 104),
        Size = UDim2.new(1, -24, 0, 48),
        BackgroundTransparency = 1,
        Text = "Ready. Auto Random is OFF.",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, Card)

    local function SetStatus(Message)
        if StatusLabel and StatusLabel.Parent then
            StatusLabel.Text = tostring(Message)
        end
    end

    local function RefreshAutoButton()
        local Enabled = AutoRandomEnabled
        AutoButton.Text = Enabled and "Auto: ON" or "Auto: OFF"
        AutoButton.TextColor3 = Enabled and Colors.Text or Colors.Muted
        AutoButton.BackgroundColor3 = Enabled
            and Color3.fromRGB(70, 73, 80)
            or Colors.PanelHover
    end

    local function FormatRemaining(Seconds)
        Seconds = math.max(0, math.floor(Seconds))
        local Hours = math.floor(Seconds / 3600)
        local Minutes = math.floor((Seconds % 3600) / 60)
        local Remainder = Seconds % 60
        return string.format("%02d:%02d:%02d", Hours, Minutes, Remainder)
    end

    local function SummarizeResult(Value)
        if Value == nil then return "nil" end
        if type(Value) == "string" or type(Value) == "number" or type(Value) == "boolean" then
            return tostring(Value)
        end
        if type(Value) == "table" then
            local Parts = {}
            for Key, Item in pairs(Value) do
                if type(Item) ~= "table" then
                    table.insert(Parts, tostring(Key) .. "=" .. tostring(Item))
                end
            end
            table.sort(Parts)
            if #Parts > 0 then return table.concat(Parts, ", ") end
            return "table response"
        end
        return typeof(Value)
    end

    local function GetGachaRemote()
        local Modules = ReplicatedStorage:FindFirstChild("Modules")
        local Net = Modules and Modules:FindFirstChild("Net")
        local Remote = Net and Net:FindFirstChild("RF/GachaNetworkRF")
        if Remote and Remote:IsA("RemoteFunction") then return Remote end
        return nil
    end

    local function GetPlayerLevel()
        local Data = LocalPlayer:FindFirstChild("Data")
        local Level = Data and Data:FindFirstChild("Level")
        return Level and tonumber(Level.Value) or nil
    end

    local function InvokeGacha()
        local Level = GetPlayerLevel()
        if Level and Level < 50 then
            return false, "Zioles Gacha requires level 50."
        end

        local Remote = GetGachaRemote()
        if not Remote then return false, "GachaNetworkRF is unavailable." end

        local CheckSuccess, CheckResult = pcall(function()
            return Remote:InvokeServer({
                BoxName = "ZiolesGacha",
                Context = "Check",
                SpokeNPC = "Blox Fruit Gacha",
            })
        end)
        if not CheckSuccess then
            return false, "Gacha check failed: " .. tostring(CheckResult)
        end

        local PurchaseSuccess, PurchaseResult = pcall(function()
            return Remote:InvokeServer({
                BoxName = "ZiolesGacha",
                Context = "Purchase",
            })
        end)
        if not PurchaseSuccess then
            return false, "Gacha purchase request failed: " .. tostring(PurchaseResult)
        end
        return true, PurchaseResult, CheckResult
    end

    local function RequestRoll()
        if IsRequesting then
            SetStatus("A gacha request is already running.")
            return false
        end

        local Remaining = NextRollAt - os.time()
        if Remaining > 0 then
            SetStatus("Next local attempt in " .. FormatRemaining(Remaining) .. ".")
            return false
        end

        IsRequesting = true
        RollButton.Text = "Checking..."
        RollButton.AutoButtonColor = false
        SetStatus("Checking Zioles Gacha...")

        local Success, Result, CheckResult = InvokeGacha()
        IsRequesting = false
        RollButton.Text = "Random once"
        RollButton.AutoButtonColor = true

        if Success then
            NextRollAt = os.time() + GACHA_COOLDOWN
            local ResponseText = SummarizeResult(Result)
            SetStatus("Purchase request returned: " .. ResponseText
                .. ". Next local attempt in " .. FormatRemaining(GACHA_COOLDOWN)
                .. ". Server decides whether the roll is accepted.")
            warn("[BF Control] Zioles Gacha response: " .. ResponseText
                .. " | Check: " .. SummarizeResult(CheckResult))
            return true
        end

        NextRollAt = os.time() + RETRY_COOLDOWN
        SetStatus(tostring(Result) .. " Retry in " .. FormatRemaining(RETRY_COOLDOWN) .. ".")
        warn("[BF Control] " .. tostring(Result))
        return false
    end

    local function SetAutoRandom(Enabled)
        AutoRandomEnabled = Enabled == true
        WorkerToken = WorkerToken + 1
        local Token = WorkerToken
        RefreshAutoButton()

        if not AutoRandomEnabled then
            SetStatus("Auto Random Fruit is OFF.")
            return
        end

        SetStatus("Auto Random Fruit is ON. Waiting for an available roll.")
        task.spawn(function()
            while AutoRandomEnabled
                and WorkerToken == Token
                and State.Generation == Generation
                and UI.ScreenGui.Parent do
                local Remaining = NextRollAt - os.time()
                if Remaining <= 0 then
                    RequestRoll()
                    task.wait(1)
                else
                    SetStatus("Auto Random Fruit ON — next attempt in " .. FormatRemaining(Remaining) .. ".")
                    task.wait(1)
                end
            end
        end)
    end


    -- Fruit storage helpers -------------------------------------------------
    -- Public helper methods are exposed through Context.FruitStorage for later modules.
    local StorageModules = {}
    local StorageModuleError = nil
    do
        local Ok, Result = pcall(function()
            local ItemReplicationModule = ReplicatedStorage:FindFirstChild("ItemReplicationService")
            local ItemConfigModule = ReplicatedStorage:FindFirstChild("ItemConfig")
            local Economy = ReplicatedStorage:FindFirstChild("Economy")
            local ItemIdModule = Economy and Economy:FindFirstChild("ItemId")
            assert(ItemReplicationModule and ItemConfigModule and ItemIdModule,
                "ItemReplicationService / ItemConfig / Economy.ItemId unavailable")

            local ItemReplicationService = require(ItemReplicationModule)
            local ItemConfig = require(ItemConfigModule)
            local ItemId = require(ItemIdModule)

            local Keys
            local KeysModule = ItemReplicationModule:FindFirstChild("KEYS")
            if KeysModule then
                local KeysOk, KeysResult = pcall(require, KeysModule)
                if KeysOk then Keys = KeysResult end
            end
            Keys = Keys or ItemReplicationService.KEYS
            assert(Keys and Keys.QUANTITY, "ItemReplicationService QUANTITY key unavailable")

            return {
                ItemReplicationService = ItemReplicationService,
                ItemConfig = ItemConfig,
                ItemId = ItemId,
                Keys = Keys,
            }
        end)

        if Ok then
            StorageModules = Result
        else
            StorageModuleError = tostring(Result)
        end
    end

    local CommF = Context.CommF
        or (ReplicatedStorage:FindFirstChild("Remotes")
            and ReplicatedStorage.Remotes:FindFirstChild("CommF_"))

    local function UnwrapModuleResult(Value)
        if type(Value) ~= "table" then
            return Value
        end

        if type(Value.isOk) == "function" then
            local Ok, IsOk = pcall(function()
                return Value:isOk()
            end)
            if not Ok or not IsOk then
                return nil
            end
            local UnwrapOk, Result = pcall(function()
                return Value:unwrap()
            end)
            return UnwrapOk and Result or nil
        end

        if type(Value.unwrap) == "function" then
            local Ok, Result = pcall(function()
                return Value:unwrap()
            end)
            return Ok and Result or nil
        end

        return Value
    end

    local function ResolveItemConfig(ItemIdValue)
        local ItemConfig = StorageModules.ItemConfig

        if type(ItemConfig.tryGet) == "function" then
            local Ok, Value = pcall(function()
                return ItemConfig.tryGet(ItemIdValue)
            end)
            if Ok then
                local Config = UnwrapModuleResult(Value)
                if type(Config) == "table" then
                    return Config
                end
            end
        end

        if type(ItemConfig.match) == "function" then
            local Ok, Value = pcall(function()
                return ItemConfig.match(ItemIdValue)
            end)
            if Ok then
                local Config = UnwrapModuleResult(Value)
                if type(Config) == "table" then
                    return Config
                end
            end
        end

        return nil
    end

    local function GetFruitToolInfo(Tool)
        if not Tool or not Tool:IsA("Tool") then
            return nil
        end

        local ItemIdValue = Tool:GetAttribute("ItemId")
        if type(ItemIdValue) ~= "number" then
            return nil
        end
        if StorageModuleError then
            return nil, StorageModuleError
        end

        local Config = ResolveItemConfig(ItemIdValue)
        local Definition = Config and (Config.Index or Config.Data or Config)
        if type(Definition) ~= "table" or Definition.IdType ~= "PhysicalMoveset" then
            return nil
        end

        local OriginalName = Tool:GetAttribute("OriginalName")
        if type(OriginalName) ~= "string" or OriginalName == "" then
            return nil, "missing OriginalName attribute"
        end

        return OriginalName, nil, ItemIdValue
    end

    local function GetCarriedFruits()
        local Result = {}
        local Seen = {}

        -- Prefer Backpack tools so the currently equipped item is left alone when possible.
        local Containers = {
            LocalPlayer:FindFirstChild("Backpack"),
            LocalPlayer.Character,
        }

        for _, Container in ipairs(Containers) do
            if Container then
                for _, Tool in ipairs(Container:GetChildren()) do
                    if Tool:IsA("Tool") and not Seen[Tool] then
                        local StorageKey = GetFruitToolInfo(Tool)
                        if StorageKey then
                            Seen[Tool] = true
                            table.insert(Result, {
                                Tool = Tool,
                                Name = StorageKey,
                                Location = Container == LocalPlayer.Character and "Character" or "Backpack",
                            })
                        end
                    end
                end
            end
        end

        return Result
    end

    local function GetStoredFruits()
        if StorageModuleError then
            return nil, StorageModuleError
        end

        local Service = StorageModules.ItemReplicationService
        local ItemConfig = StorageModules.ItemConfig
        local ItemId = StorageModules.ItemId
        local Keys = StorageModules.Keys

        local OkItems, Items = pcall(function()
            return Service:GetItems(Keys.QUANTITY)
        end)
        if not OkItems then
            return nil, "GetItems failed: " .. tostring(Items)
        end
        if type(Items) ~= "table" then
            return nil, "GetItems did not return a table."
        end

        local ByName = {}
        for _, Entry in pairs(Items) do
            if type(Entry) == "table" then
                local Quantity = tonumber(Entry.Value) or 0
                local ItemIdValue = Entry.ItemId

                if Quantity > 0 and ItemIdValue ~= nil then
                    local Config = ResolveItemConfig(ItemIdValue)
                    local Definition = Config and (Config.Index or Config.Data or Config)
                    local ItemType = type(Definition) == "table"
                        and Definition.IdType
                        or nil

                    if ItemType == "PhysicalMoveset" then
                        local Ok, DataResult = pcall(function()
                            return ItemId.getDataFromId(ItemIdValue)
                        end)
                        if Ok then
                            local Data = UnwrapModuleResult(DataResult)
                            local StorageKey = type(Data) == "table" and Data.StorageKey or nil
                            if type(StorageKey) == "string" and StorageKey ~= "" then
                                ByName[StorageKey] = (ByName[StorageKey] or 0) + Quantity
                            end
                        end
                    end
                end
            end
        end

        local Result = {}
        for StorageKey, Quantity in pairs(ByName) do
            table.insert(Result, {
                Name = StorageKey,
                Count = Quantity,
            })
        end
        table.sort(Result, function(A, B)
            return A.Name < B.Name
        end)

        return Result
    end

    local function GetStoredFruitCounts()
        local Fruits, ErrorMessage = GetStoredFruits()
        if not Fruits then
            return nil, ErrorMessage
        end

        local Counts = {}
        for _, Fruit in ipairs(Fruits) do
            Counts[Fruit.Name] = Fruit.Count
        end
        return Counts
    end

    local function GetStorageKeyFromItemId(ItemIdValue)
        if type(ItemIdValue) ~= "number" then
            return nil
        end

        local Config = ResolveItemConfig(ItemIdValue)
        local Definition = Config and (Config.Index or Config.Data or Config)
        if type(Definition) ~= "table" or Definition.IdType ~= "PhysicalMoveset" then
            return nil
        end

        local Ok, DataResult = pcall(function()
            return StorageModules.ItemId.getDataFromId(ItemIdValue)
        end)
        if not Ok then
            return nil
        end

        local Data = UnwrapModuleResult(DataResult)
        local StorageKey = type(Data) == "table" and Data.StorageKey or nil
        if type(StorageKey) == "string" and StorageKey ~= "" then
            return StorageKey
        end
        return nil
    end

    local function StoreFruitTool(Tool)
        if not CommF then
            return false, "unavailable", "CommF_ is unavailable."
        end

        local StorageKey, Problem = GetFruitToolInfo(Tool)
        if not StorageKey then
            return false, "invalid", Problem or "Not a physical Blox Fruit Tool."
        end

        local Backpack = LocalPlayer:FindFirstChild("Backpack")
        if Tool.Parent ~= LocalPlayer.Character and Tool.Parent ~= Backpack then
            return false, "invalid", "Fruit Tool is no longer in Backpack / Character."
        end

        local Ok, Result = pcall(function()
            return CommF:InvokeServer("StoreFruit", StorageKey, Tool)
        end)

        if not Ok then
            return false, "error", tostring(Result)
        end

        -- The game's own Store dialogue treats a numeric response as the
        -- per-fruit capacity reached, not as a successful storage operation.
        if type(Result) == "number" then
            return false, "full", math.max(1, math.floor(Result)), StorageKey
        end
        if Result == true then
            return true, "stored", StorageKey
        end

        return false, "rejected", Result, StorageKey
    end

    local function LoadStoredFruit(StorageKey)
        if not CommF then
            return false, "CommF_ is unavailable."
        end
        if type(StorageKey) ~= "string" or StorageKey == "" then
            return false, "Invalid fruit storage key."
        end

        local Ok, Result = pcall(function()
            return CommF:InvokeServer("LoadFruit", StorageKey)
        end)
        if not Ok then
            return false, tostring(Result)
        end
        return Result == true, Result
    end

    -- Keep the storage API reusable by later tabs/modules; only Auto Store is exposed here.
    Context.FruitStorage = {
        StorageReady = StorageModuleError == nil,
        StorageError = StorageModuleError,
        GetFruitToolInfo = GetFruitToolInfo,
        GetCarriedFruits = GetCarriedFruits,
        GetStoredFruits = GetStoredFruits,
        GetStoredFruitCounts = GetStoredFruitCounts,
        StoreFruitTool = StoreFruitTool,
        LoadStoredFruit = LoadStoredFruit,
    }

    -- Auto Store UI ----------------------------------------------------------
    local StorageCard = Create("Frame", {
        Name = "FruitStorageCard",
        Position = UDim2.fromOffset(12, 188),
        Size = UDim2.new(1, -24, 0, 100),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(StorageCard, 6)
    AddStroke(StorageCard, Colors.Border, 0.35)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -24, 0, 20),
        BackgroundTransparency = 1,
        Text = "Fruit Storage",
        TextColor3 = Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, StorageCard)

    local AutoStoreButton = Create("TextButton", {
        Name = "AutoStoreFruit",
        Position = UDim2.fromOffset(12, 34),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Auto Store Fruit: OFF",
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, StorageCard)
    AddCorner(AutoStoreButton, 5)
    AddStroke(AutoStoreButton, Colors.Border, 0.3)

    local AutoStoreStatus = Create("TextLabel", {
        Name = "AutoStoreFruitStatus",
        Position = UDim2.fromOffset(12, 68),
        Size = UDim2.new(1, -24, 0, 24),
        BackgroundTransparency = 1,
        Text = "OFF. Only physical fruits are stored; duplicates respect server capacity.",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, StorageCard)

    local AutoStoreEnabled = Context.Config.AutoStoreFruitEnabled == true
    local AutoStoreBusy = false
    local AutoStoreToken = 0
    local AutoStoreCapacity = nil
    local AutoStoreTried = setmetatable({}, { __mode = "k" })
    local AutoStoreLocalCounts = {}
    local AutoStoreObservedTools = setmetatable({}, { __mode = "k" })
    local AutoStoreProtectedTools = setmetatable({}, { __mode = "k" })
    local AutoStorePendingTools = setmetatable({}, { __mode = "k" })
    local AutoStoreLoadSuppressions = {}
    local AutoStoreScanQueued = false
    local NEW_TOOL_GRACE = 1.6
    local LOAD_EVENT_WINDOW = 5

    local function SetAutoStoreStatus(Message, IsError)
        if AutoStoreStatus and AutoStoreStatus.Parent then
            AutoStoreStatus.Text = tostring(Message)
            AutoStoreStatus.TextColor3 = IsError
                and Color3.fromRGB(226, 150, 150)
                or Colors.Muted
        end
    end

    local function RefreshAutoStoreButton()
        AutoStoreButton.Text = AutoStoreEnabled and "Auto Store Fruit: ON" or "Auto Store Fruit: OFF"
        AutoStoreButton.TextColor3 = AutoStoreEnabled and Colors.Text or Colors.Muted
        AutoStoreButton.BackgroundColor3 = AutoStoreEnabled
            and Color3.fromRGB(70, 73, 80)
            or Colors.PanelHover
    end

    local function AutoStoreStep()
        if not AutoStoreEnabled or AutoStoreBusy
            or State.RaidFruitPreparationBusy == true then
            return
        end
        if State.Generation ~= Generation or not UI.ScreenGui.Parent then
            return
        end
        if StorageModuleError then
            SetAutoStoreStatus("Inventory API unavailable: " .. StorageModuleError, true)
            return
        end

        local Counts, CountError = GetStoredFruitCounts()
        if not Counts then
            SetAutoStoreStatus("Cannot read stored fruits: " .. tostring(CountError), true)
            return
        end

        for Name, Count in pairs(AutoStoreLocalCounts) do
            Counts[Name] = math.max(Counts[Name] or 0, Count)
        end

        local Carried = GetCarriedFruits()
        local Candidate = nil
        local HasFullFruit = false
        local HasProtectedFruit = false
        local HasPendingFruit = false

        for _, Entry in ipairs(Carried) do
            local Tool = Entry.Tool
            AutoStoreObservedTools[Tool] = true

            if AutoStoreProtectedTools[Tool] then
                HasProtectedFruit = true
            elseif AutoStorePendingTools[Tool] then
                HasPendingFruit = true
            else
                local StoredCount = Counts[Entry.Name] or 0
                local RetryAt = AutoStoreTried[Tool]
                local RetryReady = RetryAt == nil or os.clock() >= RetryAt
                local HasCapacity = AutoStoreCapacity == nil or StoredCount < AutoStoreCapacity

                if not HasCapacity then
                    HasFullFruit = true
                elseif RetryReady then
                    Candidate = Entry
                    break
                end
            end
        end

        if not Candidate then
            if #Carried == 0 then
                SetAutoStoreStatus("ON. No physical fruit in Backpack / Character.", false)
            elseif HasPendingFruit then
                SetAutoStoreStatus("ON. Checking newly added fruit...", false)
            elseif HasFullFruit then
                SetAutoStoreStatus("ON. Carried duplicates are at storage capacity ("
                    .. tostring(AutoStoreCapacity) .. " per fruit).", false)
            elseif HasProtectedFruit then
                SetAutoStoreStatus("ON. Fruit loaded from storage is left in your inventory.", false)
            else
                SetAutoStoreStatus("ON. Waiting before retrying a fruit that the server rejected.", false)
            end
            return
        end

        AutoStoreBusy = true
        State.AutoStoreFruitBusy = true
        AutoStoreTried[Candidate.Tool] = os.clock() + 20

        task.spawn(function()
            local CallOk, Success, StateName, Detail, StorageKey =
                pcall(StoreFruitTool, Candidate.Tool)
            if State.Generation == Generation then
                State.AutoStoreFruitBusy = false
            end

            if not CallOk then
                AutoStoreTried[Candidate.Tool] = os.clock() + 30
                SetAutoStoreStatus("Could not store " .. tostring(Candidate.Name)
                    .. ": " .. tostring(Success), true)
            elseif Success and StateName == "stored" then
                AutoStoreTried[Candidate.Tool] = math.huge
                AutoStoreLocalCounts[Detail] = (AutoStoreLocalCounts[Detail] or 0) + 1
                SetAutoStoreStatus("Stored " .. tostring(Detail) .. ".", false)
            elseif StateName == "full" then
                AutoStoreCapacity = Detail
                AutoStoreLocalCounts[StorageKey] = math.max(
                    AutoStoreLocalCounts[StorageKey] or 0,
                    AutoStoreCapacity
                )
                AutoStoreTried[Candidate.Tool] = math.huge
                SetAutoStoreStatus("Storage full for " .. tostring(StorageKey)
                    .. " (capacity " .. tostring(AutoStoreCapacity)
                    .. " of each fruit). No purchase will be made.", true)
            else
                AutoStoreTried[Candidate.Tool] = os.clock() + 30
                SetAutoStoreStatus("Could not store " .. tostring(Candidate.Name)
                    .. ": " .. tostring(Detail or StateName), true)
            end

            AutoStoreBusy = false
        end)
    end

    local function QueueAutoStoreStep()
        if not AutoStoreEnabled or AutoStoreScanQueued then
            return
        end

        AutoStoreScanQueued = true
        task.delay(0.12, function()
            AutoStoreScanQueued = false
            if AutoStoreEnabled and State.Generation == Generation and UI.ScreenGui.Parent then
                AutoStoreStep()
            end
        end)
    end

    local function OnNewFruitTool(Tool)
        if not AutoStoreEnabled or not Tool:IsA("Tool") or AutoStoreObservedTools[Tool] then
            return
        end

        -- The same Tool moves Backpack <-> Character when equipped. Observe it only once.
        AutoStoreObservedTools[Tool] = true
        AutoStorePendingTools[Tool] = true

        task.delay(NEW_TOOL_GRACE, function()
            AutoStorePendingTools[Tool] = nil
            if not AutoStoreEnabled or State.Generation ~= Generation then
                return
            end

            local StorageKey = GetFruitToolInfo(Tool)
            if not StorageKey then
                QueueAutoStoreStep()
                return
            end

            local Backpack = LocalPlayer:FindFirstChild("Backpack")
            if Tool.Parent ~= Backpack and Tool.Parent ~= LocalPlayer.Character then
                return
            end

            local Suppression = AutoStoreLoadSuppressions[StorageKey]
            if Suppression then
                if os.clock() <= Suppression.ExpiresAt and Suppression.Count > 0 then
                    Suppression.Count = Suppression.Count - 1
                    if Suppression.Count <= 0 then
                        AutoStoreLoadSuppressions[StorageKey] = nil
                    end

                    -- A quantity decrease in storage paired with this new Tool means
                    -- the player loaded this fruit intentionally. Do not put it back.
                    AutoStoreProtectedTools[Tool] = true
                    AutoStoreTried[Tool] = math.huge
                    SetAutoStoreStatus("Loaded " .. tostring(StorageKey)
                        .. " from storage. Leaving it in your inventory.", false)
                    return
                elseif os.clock() > Suppression.ExpiresAt then
                    AutoStoreLoadSuppressions[StorageKey] = nil
                end
            end

            QueueAutoStoreStep()
        end)
    end

    local WatchedContainers = setmetatable({}, { __mode = "k" })
    local function WatchContainer(Container)
        if not Container or WatchedContainers[Container] then
            return
        end

        WatchedContainers[Container] = true
        local Connection = Container.ChildAdded:Connect(OnNewFruitTool)
        if type(Context.KeepUIConnection) == "function" then
            Context.KeepUIConnection(Connection)
        end
    end

    WatchContainer(LocalPlayer:FindFirstChild("Backpack"))
    WatchContainer(LocalPlayer.Character)

    local BackpackAddedConnection = LocalPlayer.ChildAdded:Connect(function(Child)
        if Child.Name == "Backpack" then
            WatchContainer(Child)
        end
    end)
    local CharacterAddedConnection = LocalPlayer.CharacterAdded:Connect(WatchContainer)
    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(BackpackAddedConnection)
        Context.KeepUIConnection(CharacterAddedConnection)
    end

    -- Blox Fruits exposes quantity replication events. A decrease paired with a new
    -- carried Tool identifies a manual LoadFruit action and protects that Tool.
    local QuantityChangedOk, QuantityChangedConnection = pcall(function()
        local Service = StorageModules.ItemReplicationService
        local Keys = StorageModules.Keys
        assert(type(Service.ConnectOnKeyChanged) == "function", "ConnectOnKeyChanged unavailable")

        return Service:ConnectOnKeyChanged(Keys.QUANTITY, function(ItemIdValue, NetworkedUID, NewValue, OldValue)
            if State.Generation ~= Generation then
                return
            end

            local StorageKey = GetStorageKeyFromItemId(ItemIdValue)
            if not StorageKey then
                return
            end

            local NewCount = tonumber(NewValue) or 0
            local OldCount = tonumber(OldValue) or 0
            if NewCount < OldCount then
                local Suppression = AutoStoreLoadSuppressions[StorageKey]
                if not Suppression or os.clock() > Suppression.ExpiresAt then
                    Suppression = { Count = 0, ExpiresAt = os.clock() + LOAD_EVENT_WINDOW }
                    AutoStoreLoadSuppressions[StorageKey] = Suppression
                end
                Suppression.Count = Suppression.Count + math.max(1, math.ceil(OldCount - NewCount))
                Suppression.ExpiresAt = os.clock() + LOAD_EVENT_WINDOW
            end

            task.defer(function()
                if State.Generation ~= Generation then
                    return
                end

                local Counts = GetStoredFruitCounts()
                if Counts then
                    -- Replace stale local counts with the replicated server value.
                    AutoStoreLocalCounts[StorageKey] = Counts[StorageKey] or 0
                end
                QueueAutoStoreStep()
            end)
        end)
    end)

    if QuantityChangedOk and type(QuantityChangedConnection) == "function"
        and type(Context.KeepUIConnection) == "function" then
        -- ConnectOnKeyChanged returns a cleanup function, unlike RBXScriptConnection.
        Context.KeepUIConnection({
            Disconnect = function()
                pcall(QuantityChangedConnection)
            end,
        })
    elseif not QuantityChangedOk then
        warn("[BF Control] Auto Store quantity event unavailable; periodic scan remains active: "
            .. tostring(QuantityChangedConnection))
    end

    local function SetAutoStore(Enabled, SavePreference)
        AutoStoreEnabled = Enabled == true
        Context.Config.AutoStoreFruitEnabled = AutoStoreEnabled
        if SavePreference ~= false and type(Context.SaveSettings) == "function" then
            Context.SaveSettings()
        end

        AutoStoreToken = AutoStoreToken + 1
        local Token = AutoStoreToken

        if not AutoStoreEnabled then
            RefreshAutoStoreButton()
            SetAutoStoreStatus("OFF.", false)
            return
        end

        -- Re-probe the server's per-fruit capacity whenever the toggle is enabled.
        AutoStoreCapacity = nil
        AutoStoreTried = setmetatable({}, { __mode = "k" })
        AutoStoreLocalCounts = {}
        RefreshAutoStoreButton()
        SetAutoStoreStatus("ON. Checking carried fruits and storage capacity...", false)

        task.spawn(function()
            while AutoStoreEnabled
                and AutoStoreToken == Token
                and State.Generation == Generation
                and UI.ScreenGui.Parent do
                AutoStoreStep()
                task.wait(5) -- fallback reconciliation; item/quantity events trigger immediate scans
            end
        end)
    end

    local AutoStoreConnection = AutoStoreButton.MouseButton1Click:Connect(function()
        SetAutoStore(not AutoStoreEnabled)
    end)

    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(AutoStoreConnection)
    end

    if StorageModuleError then
        SetAutoStoreStatus("Inventory API unavailable: " .. StorageModuleError, true)
    elseif not CommF then
        SetAutoStoreStatus("CommF_ is unavailable.", true)
    end

    -- Resume the saved Auto Store preference after the Fruit module is ready.
    SetAutoStore(AutoStoreEnabled, false)

    local RollConnection = RollButton.MouseButton1Click:Connect(function()
        task.spawn(RequestRoll)
    end)
    local AutoConnection = AutoButton.MouseButton1Click:Connect(function()
        SetAutoRandom(not AutoRandomEnabled)
    end)

    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(RollConnection)
        Context.KeepUIConnection(AutoConnection)
    end
    RefreshAutoButton()
end
