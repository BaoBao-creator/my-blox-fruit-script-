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


    -- Fruit storage ---------------------------------------------------------
    -- The service/API paths below were verified in the user's live client.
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

    local StorageCard = Create("Frame", {
        Name = "FruitStorageCard",
        Position = UDim2.fromOffset(12, 188),
        Size = UDim2.new(1, -24, 0, 394),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(StorageCard, 6)
    AddStroke(StorageCard, Colors.Border, 0.35)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 9),
        Size = UDim2.new(1, -132, 0, 22),
        BackgroundTransparency = 1,
        Text = "Fruit Storage",
        TextColor3 = Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, StorageCard)

    local RefreshStorageButton = Create("TextButton", {
        Name = "RefreshFruitStorage",
        Position = UDim2.new(1, -112, 0, 8),
        Size = UDim2.fromOffset(100, 26),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Refresh",
        TextColor3 = Colors.Text,
        TextSize = 9,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, StorageCard)
    AddCorner(RefreshStorageButton, 5)
    AddStroke(RefreshStorageButton, Colors.Border, 0.3)

    local StoreDropdown = Create("TextButton", {
        Name = "CarriedFruitDropdown",
        Position = UDim2.fromOffset(12, 40),
        Size = UDim2.new(1, -24, 0, 32),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        Text = "Select fruit in Backpack / Character",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = true,
        ZIndex = 3,
    }, StorageCard)
    AddCorner(StoreDropdown, 5)
    AddStroke(StoreDropdown, Colors.Border, 0.25)

    local StoreList = Create("ScrollingFrame", {
        Name = "CarriedFruitOptions",
        Position = UDim2.fromOffset(12, 76),
        Size = UDim2.new(1, -24, 0, 84),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        Visible = false,
        Active = true,
        ZIndex = 8,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Colors.Muted,
    }, StorageCard)
    AddCorner(StoreList, 5)
    AddStroke(StoreList, Colors.Border, 0.25)

    Create("UIPadding", {
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 4),
    }, StoreList)
    Create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 3),
    }, StoreList)

    local StoreButton = Create("TextButton", {
        Name = "StoreSelectedFruit",
        Position = UDim2.fromOffset(12, 166),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Store Selected Fruit",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, StorageCard)
    AddCorner(StoreButton, 5)
    AddStroke(StoreButton, Colors.Border, 0.3)

    local StoredDropdown = Create("TextButton", {
        Name = "StoredFruitDropdown",
        Position = UDim2.fromOffset(12, 204),
        Size = UDim2.new(1, -24, 0, 32),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        Text = "Select stored fruit",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = true,
        ZIndex = 3,
    }, StorageCard)
    AddCorner(StoredDropdown, 5)
    AddStroke(StoredDropdown, Colors.Border, 0.25)

    local StoredList = Create("ScrollingFrame", {
        Name = "StoredFruitOptions",
        Position = UDim2.fromOffset(12, 240),
        Size = UDim2.new(1, -24, 0, 84),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        Visible = false,
        Active = true,
        ZIndex = 8,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Colors.Muted,
    }, StorageCard)
    AddCorner(StoredList, 5)
    AddStroke(StoredList, Colors.Border, 0.25)

    Create("UIPadding", {
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 4),
    }, StoredList)
    Create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 3),
    }, StoredList)

    local LoadButton = Create("TextButton", {
        Name = "LoadSelectedFruit",
        Position = UDim2.fromOffset(12, 330),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Load Selected Fruit",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, StorageCard)
    AddCorner(LoadButton, 5)
    AddStroke(LoadButton, Colors.Border, 0.3)

    local StorageStatus = Create("TextLabel", {
        Name = "FruitStorageStatus",
        Position = UDim2.fromOffset(12, 364),
        Size = UDim2.new(1, -24, 0, 24),
        BackgroundTransparency = 1,
        Text = "Loading fruit storage...",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, StorageCard)

    local CarriedFruits = {}
    local StoredFruits = {}
    local SelectedCarriedIndex = nil
    local SelectedStoredIndex = nil
    local StorageBusy = false
    local ActiveStorageDropdown = nil

    local function SetStorageStatus(Message, IsError)
        if StorageStatus and StorageStatus.Parent then
            StorageStatus.Text = tostring(Message)
            StorageStatus.TextColor3 = IsError
                and Color3.fromRGB(226, 150, 150)
                or Colors.Muted
        end
    end

    local function DisplayStorageName(StorageKey)
        if type(StorageKey) ~= "string" then
            return tostring(StorageKey)
        end

        local Middle = math.floor(#StorageKey / 2) + 1
        if #StorageKey % 2 == 1 and StorageKey:sub(Middle, Middle) == "-" then
            local Left = StorageKey:sub(1, Middle - 1)
            local Right = StorageKey:sub(Middle + 1)
            if Left == Right then
                return Left .. " Fruit"
            end
        end

        return StorageKey
    end

    local function GetFruitStorageKey(Tool)
        if not Tool or not Tool:IsA("Tool") then
            return nil
        end

        local LooksLikeFruit = Tool.Name:match(" Fruit$") ~= nil
            or Tool:FindFirstChild("Fruit") ~= nil
        if not LooksLikeFruit then
            return nil
        end

        local OriginalName = Tool:GetAttribute("OriginalName")
        if type(OriginalName) == "string" and OriginalName:find("-", 1, true) then
            return OriginalName
        end

        -- Fruit tool names follow the visible "<name> Fruit" format.
        -- The duplicated key is only a fallback when OriginalName is absent.
        local BaseName = Tool.Name:match("^(.*) Fruit$")
        if BaseName and BaseName ~= "" then
            return BaseName .. "-" .. BaseName
        end

        return nil
    end

    local function GetCarriedFruits()
        local Result = {}
        local Seen = {}

        local function Scan(Container, Location)
            if not Container then return end

            for _, Item in ipairs(Container:GetChildren()) do
                if Item:IsA("Tool") then
                    local StorageKey = GetFruitStorageKey(Item)
                    if StorageKey and not Seen[Item] then
                        Seen[Item] = true
                        table.insert(Result, {
                            Tool = Item,
                            StorageKey = StorageKey,
                            Location = Location,
                        })
                    end
                end
            end
        end

        Scan(LocalPlayer.Character, "Equipped")
        Scan(LocalPlayer:FindFirstChild("Backpack"), "Backpack")

        table.sort(Result, function(A, B)
            local AName = DisplayStorageName(A.StorageKey)
            local BName = DisplayStorageName(B.StorageKey)
            if AName == BName then
                return A.Location < B.Location
            end
            return AName < BName
        end)

        return Result
    end

    local function UnwrapModuleResult(Value)
        if type(Value) ~= "table" then
            return Value
        end

        if type(Value.isOk) == "function" then
            if Value:isOk() then
                return Value:unwrap()
            end
            return nil
        end

        if type(Value.unwrap) == "function" then
            local Ok, Result = pcall(function()
                return Value:unwrap()
            end)
            if Ok then return Result end
            return nil
        end

        return Value
    end

    local function GetStoredFruits()
        if StorageModuleError then
            return nil, StorageModuleError
        end
        if not CommF then
            return nil, "CommF_ is unavailable."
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
                    local Matched
                    local MatchOk, MatchResult = pcall(function()
                        return ItemConfig.match(ItemIdValue)
                    end)
                    if MatchOk then
                        local UnwrapOk, Unwrapped = pcall(UnwrapModuleResult, MatchResult)
                        if UnwrapOk then Matched = Unwrapped end
                    end

                    if type(Matched) == "table" then
                        local Definition = Matched.Index or Matched.Data or Matched
                        local ItemType = type(Definition) == "table"
                            and (Definition.IdType or Definition.Type)
                            or nil

                        if ItemType == "PhysicalMoveset" then
                            local StorageKey
                            local DataOk, DataResult = pcall(function()
                                return ItemId.getDataFromId(ItemIdValue)
                            end)
                            if DataOk then
                                local UnwrapOk, Data = pcall(UnwrapModuleResult, DataResult)
                                if UnwrapOk and type(Data) == "table" then
                                    StorageKey = Data.StorageKey
                                end
                            end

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
                DisplayName = DisplayStorageName(StorageKey),
            })
        end

        table.sort(Result, function(A, B)
            return A.DisplayName < B.DisplayName
        end)

        return Result
    end

    local function ClearOptions(List)
        for _, Child in ipairs(List:GetChildren()) do
            if Child:IsA("TextButton") then
                Child:Destroy()
            end
        end
        List.CanvasPosition = Vector2.zero
    end

    local function SetActiveDropdown(Name)
        ActiveStorageDropdown = Name
        StoreList.Visible = Name == "carried"
        StoredList.Visible = Name == "stored"
    end

    local function RefreshCarriedOptions()
        local PreviousTool = CarriedFruits[SelectedCarriedIndex or 0]
            and CarriedFruits[SelectedCarriedIndex].Tool

        CarriedFruits = GetCarriedFruits()
        SelectedCarriedIndex = nil

        for Index, Entry in ipairs(CarriedFruits) do
            if Entry.Tool == PreviousTool then
                SelectedCarriedIndex = Index
                break
            end
        end
        if not SelectedCarriedIndex and #CarriedFruits > 0 then
            SelectedCarriedIndex = 1
        end

        ClearOptions(StoreList)
        for Index, Entry in ipairs(CarriedFruits) do
            local Label = DisplayStorageName(Entry.StorageKey) .. "  ·  " .. Entry.Location
            local Option = Create("TextButton", {
                Name = "CarriedFruitOption" .. tostring(Index),
                LayoutOrder = Index,
                Size = UDim2.new(1, -4, 0, 25),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
                Text = Label,
                TextColor3 = Colors.Text,
                TextSize = 9,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                AutoButtonColor = true,
                ZIndex = 9,
            }, StoreList)
            AddCorner(Option, 4)
            Option.MouseButton1Click:Connect(function()
                SelectedCarriedIndex = Index
                StoreDropdown.Text = Label
                SetActiveDropdown(nil)
            end)
        end

        if SelectedCarriedIndex then
            local Entry = CarriedFruits[SelectedCarriedIndex]
            StoreDropdown.Text = DisplayStorageName(Entry.StorageKey) .. "  ·  " .. Entry.Location
        else
            StoreDropdown.Text = "No fruit Tool found in Backpack / Character"
        end
    end

    local function RefreshStoredOptions()
        local PreviousName = StoredFruits[SelectedStoredIndex or 0]
            and StoredFruits[SelectedStoredIndex].Name

        local Items, ErrorMessage = GetStoredFruits()
        if not Items then
            StoredFruits = {}
            SelectedStoredIndex = nil
            ClearOptions(StoredList)
            StoredDropdown.Text = "Stored fruit list unavailable"
            SetStorageStatus(ErrorMessage or "Could not read stored fruits.", true)
            return false
        end

        StoredFruits = Items
        SelectedStoredIndex = nil
        for Index, Entry in ipairs(StoredFruits) do
            if Entry.Name == PreviousName then
                SelectedStoredIndex = Index
                break
            end
        end
        if not SelectedStoredIndex and #StoredFruits > 0 then
            SelectedStoredIndex = 1
        end

        ClearOptions(StoredList)
        for Index, Entry in ipairs(StoredFruits) do
            local Label = Entry.DisplayName
                .. "  ×" .. tostring(Entry.Count)
                .. "  [" .. Entry.Name .. "]"

            local Option = Create("TextButton", {
                Name = "StoredFruitOption" .. tostring(Index),
                LayoutOrder = Index,
                Size = UDim2.new(1, -4, 0, 25),
                BackgroundColor3 = Colors.Panel,
                BorderSizePixel = 0,
                Text = Label,
                TextColor3 = Colors.Text,
                TextSize = 9,
                Font = Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                AutoButtonColor = true,
                ZIndex = 9,
            }, StoredList)
            AddCorner(Option, 4)
            Option.MouseButton1Click:Connect(function()
                SelectedStoredIndex = Index
                StoredDropdown.Text = Label
                SetActiveDropdown(nil)
            end)
        end

        if SelectedStoredIndex then
            local Entry = StoredFruits[SelectedStoredIndex]
            StoredDropdown.Text = Entry.DisplayName
                .. "  ×" .. tostring(Entry.Count)
                .. "  [" .. Entry.Name .. "]"
        else
            StoredDropdown.Text = "No fruits stored"
        end

        return true
    end

    local function RefreshStorage(KeepCurrentStatus)
        RefreshCarriedOptions()
        local Success = RefreshStoredOptions()
        local Total = 0

        if Success then
            for _, Entry in ipairs(StoredFruits) do
                Total = Total + Entry.Count
            end

            if not KeepCurrentStatus then
                SetStorageStatus(string.format(
                    "Storage: %d fruit type(s), %d total. Backpack / Character list refreshed.",
                    #StoredFruits,
                    Total
                ), false)
            end
        end

        return Success, #StoredFruits, Total
    end

    local function IsFruitToolStillAvailable(Entry)
        if not Entry or not Entry.Tool or not Entry.Tool.Parent then
            return false
        end
        local Backpack = LocalPlayer:FindFirstChild("Backpack")
        return Entry.Tool.Parent == LocalPlayer.Character
            or Entry.Tool.Parent == Backpack
    end

    local function SetStorageBusy(Value)
        StorageBusy = Value == true
        StoreButton.AutoButtonColor = not StorageBusy
        LoadButton.AutoButtonColor = not StorageBusy
        RefreshStorageButton.AutoButtonColor = not StorageBusy
        StoreButton.Text = StorageBusy and "Storing..." or "Store Selected Fruit"
        LoadButton.Text = StorageBusy and "Loading..." or "Load Selected Fruit"
    end

    local StoreDropdownConnection = StoreDropdown.MouseButton1Click:Connect(function()
        if not StorageBusy and #CarriedFruits > 0 then
            SetActiveDropdown(ActiveStorageDropdown == "carried" and nil or "carried")
        end
    end)

    local StoredDropdownConnection = StoredDropdown.MouseButton1Click:Connect(function()
        if not StorageBusy and #StoredFruits > 0 then
            SetActiveDropdown(ActiveStorageDropdown == "stored" and nil or "stored")
        end
    end)

    local StoreConnection = StoreButton.MouseButton1Click:Connect(function()
        if StorageBusy then return end

        local Entry = CarriedFruits[SelectedCarriedIndex or 0]
        if not Entry or not IsFruitToolStillAvailable(Entry) then
            RefreshCarriedOptions()
            SetStorageStatus("Select a fruit Tool that is still in Backpack / Character.", true)
            return
        end
        if not CommF then
            SetStorageStatus("CommF_ is unavailable.", true)
            return
        end

        local Tool = Entry.Tool
        local StorageKey = GetFruitStorageKey(Tool)
        if not StorageKey then
            SetStorageStatus("Could not resolve this fruit's storage key.", true)
            return
        end

        SetActiveDropdown(nil)
        SetStorageBusy(true)
        task.spawn(function()
            local Ok, Result = pcall(function()
                return CommF:InvokeServer("StoreFruit", StorageKey, Tool)
            end)

            local OperationSuccess = Ok and (Result == true or Result == 1)
            local OperationMessage = OperationSuccess
                and ("Stored " .. DisplayStorageName(StorageKey) .. ".")
                or (Ok and ("StoreFruit response: " .. SummarizeResult(Result))
                    or ("StoreFruit error: " .. tostring(Result)))

            task.wait(0.45)
            local RefreshSuccess = RefreshStorage(true)
            if OperationSuccess then
                SetStorageStatus(OperationMessage
                    .. (RefreshSuccess and " Inventory refreshed."
                        or " Inventory refresh failed: " .. tostring(StorageStatus.Text)), not RefreshSuccess)
            else
                SetStorageStatus(OperationMessage
                    .. (RefreshSuccess and "" or " Inventory refresh failed: " .. tostring(StorageStatus.Text)), true)
            end
            SetStorageBusy(false)
        end)
    end)

    local LoadConnection = LoadButton.MouseButton1Click:Connect(function()
        if StorageBusy then return end

        local Entry = StoredFruits[SelectedStoredIndex or 0]
        if not Entry then
            SetStorageStatus("Select a fruit from storage first.", true)
            return
        end
        if not CommF then
            SetStorageStatus("CommF_ is unavailable.", true)
            return
        end

        SetActiveDropdown(nil)
        SetStorageBusy(true)
        task.spawn(function()
            local Ok, Result = pcall(function()
                return CommF:InvokeServer("LoadFruit", Entry.Name)
            end)

            local OperationSuccess = Ok and (Result == true or Result == 1)
            local OperationMessage = OperationSuccess
                and ("Loaded " .. Entry.DisplayName .. ".")
                or (Ok and ("LoadFruit response: " .. SummarizeResult(Result))
                    or ("LoadFruit error: " .. tostring(Result)))

            task.wait(0.45)
            local RefreshSuccess = RefreshStorage(true)
            if OperationSuccess then
                SetStorageStatus(OperationMessage
                    .. (RefreshSuccess and " Inventory refreshed."
                        or " Inventory refresh failed: " .. tostring(StorageStatus.Text)), not RefreshSuccess)
            else
                SetStorageStatus(OperationMessage
                    .. (RefreshSuccess and "" or " Inventory refresh failed: " .. tostring(StorageStatus.Text)), true)
            end
            SetStorageBusy(false)
        end)
    end)

    local RefreshStorageConnection = RefreshStorageButton.MouseButton1Click:Connect(function()
        if StorageBusy then return end
        SetActiveDropdown(nil)
        SetStorageStatus("Refreshing fruit inventory...", false)
        task.spawn(RefreshStorage)
    end)

    local StorageConnections = {
        StoreDropdownConnection,
        StoredDropdownConnection,
        StoreConnection,
        LoadConnection,
        RefreshStorageConnection,
    }

    if StorageModuleError then
        SetStorageStatus("Inventory API unavailable: " .. StorageModuleError, true)
    elseif not CommF then
        SetStorageStatus("CommF_ is unavailable.", true)
    else
        task.spawn(RefreshStorage)
    end


    local RollConnection = RollButton.MouseButton1Click:Connect(function()
        task.spawn(RequestRoll)
    end)
    local AutoConnection = AutoButton.MouseButton1Click:Connect(function()
        SetAutoRandom(not AutoRandomEnabled)
    end)

    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(RollConnection)
        Context.KeepUIConnection(AutoConnection)
        for _, Connection in ipairs(StorageConnections) do
            Context.KeepUIConnection(Connection)
        end
    end
    RefreshAutoButton()
end
