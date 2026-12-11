-- Blox Fruits | Shop
-- Purchases follow the current NPC dialogue flow: open the seller interaction,
-- run the style's status/prerequisite check, then submit the purchase request.
-- A successful InvokeServer call is not treated as a purchase unless the server returns success.

return function(Context)
    local CommF = Context.CommF
    local ReplicatedStorage = Context.ReplicatedStorage
    local Workspace = Context.Workspace

    local UI = Context.UI
    local Create = UI.Create
    local AddCorner = UI.AddCorner
    local AddStroke = UI.AddStroke
    local Colors = UI.Colors
    local Page = UI.ShopPage

    local NetAPI
    local function GetNetAPI()
        if NetAPI then
            return NetAPI
        end

        local Success, Result = pcall(function()
            return require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net"))
        end)
        if Success then
            NetAPI = Result
            return NetAPI
        end

        return nil, tostring(Result)
    end

    local function InvokeCommF(...)
        local Args = table.pack(...)
        local Success, Result = pcall(function()
            return CommF:InvokeServer(table.unpack(Args, 1, Args.n))
        end)
        if not Success then
            return nil, tostring(Result)
        end
        return Result, nil
    end

    local function MakeResult(Kind, Message, ServerValue)
        return {
            Kind = Kind,
            Message = Message,
            ServerValue = ServerValue,
        }
    end

    local function ServerValueText(Value)
        if Value == nil then
            return "Server returned no result"
        end
        if type(Value) == "string" then
            return Value
        end
        return "Server response: " .. tostring(Value)
    end

    local function PrepareNPC(Item)
        if not Item.NPC then
            return true
        end

        local NPCFolder = Workspace:FindFirstChild("NPCs")
        local NPC = NPCFolder and NPCFolder:FindFirstChild(Item.NPC)
        if not NPC then
            return false, Item.NPC .. " is not loaded in this sea."
        end

        local Character = Context.LocalPlayer.Character
        local PlayerRoot = Character and Character:FindFirstChild("HumanoidRootPart")
        local NPCRoot = NPC:FindFirstChild("HumanoidRootPart")
            or NPC.PrimaryPart
            or NPC:FindFirstChildWhichIsA("BasePart", true)

        if PlayerRoot and NPCRoot and (PlayerRoot.Position - NPCRoot.Position).Magnitude > 24 then
            return false, "Move within 24 studs of " .. Item.NPC .. " first."
        end

        local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local OnTalkToNPC = Remotes and Remotes:FindFirstChild("OnTalkToNPC")
        if not OnTalkToNPC or not OnTalkToNPC:IsA("RemoteEvent") then
            return false, "OnTalkToNPC remote is unavailable."
        end

        -- Match the game's own NPC interaction event observed in Remote Inspector.
        OnTalkToNPC:FireServer(NPC)
        task.wait(0.15)

        if Item.GuideId then
            local API, APIError = GetNetAPI()
            if API then
                pcall(function()
                    API:RemoteFunction("BonusMomentsGuide"):InvokeServer(
                        "InteractQuestGiver",
                        Item.GuideId
                    )
                end)
            else
                warn("[BF Control] BonusMomentsGuide unavailable: " .. tostring(APIError))
            end
        end

        if Item.DragonQuestHandshake then
            local API, APIError = GetNetAPI()
            if not API then
                return false, "Dragon quest handshake unavailable: " .. tostring(APIError)
            end

            local Success, ErrorMessage = pcall(function()
                API:RemoteFunction("InteractDragonQuest"):InvokeServer({
                    NPC = "Uzoth",
                    Command = "Speak",
                })
            end)
            if not Success then
                return false, "Uzoth interaction failed: " .. tostring(ErrorMessage)
            end
            task.wait(0.1)
        end

        return true
    end

    local function IsCommFPathEcho(Value)
        return type(Value) == "string"
            and Value == "ReplicatedStorage.Remotes.CommF_"
    end

    local function HasStyleTool(Item)
        if not Item.ToolNames then
            return false
        end

        local Character = Context.LocalPlayer.Character
        local Backpack = Context.LocalPlayer:FindFirstChildOfClass("Backpack")
        for _, ToolName in ipairs(Item.ToolNames) do
            if (Character and Character:FindFirstChild(ToolName))
                or (Backpack and Backpack:FindFirstChild(ToolName)) then
                return true
            end
        end

        return false
    end

    local function InterpretPurchase(Item, Value, HadStyleBefore)
        if Value == 1 or Value == true then
            return MakeResult("success", Item.Name .. " purchase accepted by server.", Value)
        end

        if IsCommFPathEcho(Value) and HasStyleTool(Item) then
            if HadStyleBefore then
                return MakeResult("blocked", "You already have " .. Item.Name .. " in Character/Backpack.", Value)
            end
            return MakeResult("success", Item.Name .. " appeared in Character/Backpack.", Value)
        end

        local Message = Item.ResultMessages and Item.ResultMessages[Value]
        if Message then
            return MakeResult("blocked", Message, Value)
        end

        if IsCommFPathEcho(Value) then
            return MakeResult(
                "unknown",
                "CommF_ returned its own path, not a purchase result. Purchase is unconfirmed; check Character/Backpack.",
                Value
            )
        end

        return MakeResult("unknown", ServerValueText(Value), Value)
    end

    local function BuyStyle(Item)
        local HadStyleBefore = HasStyleTool(Item)
        local Ready, PrepareError = PrepareNPC(Item)
        if not Ready then
            return MakeResult("blocked", PrepareError)
        end

        if Item.Command == "BuyElectro" then
            local QuestState, QuestError = InvokeCommF("ElectroQuestState")
            if QuestError then
                return MakeResult("error", "Electro quest check failed: " .. QuestError)
            end

            if QuestState == 0 or QuestState == 5 then
                local Accepted, AcceptError = InvokeCommF("AcceptElectroQuest")
                if AcceptError then
                    return MakeResult("error", "Could not accept Electro quest: " .. AcceptError)
                end
                if Accepted == 1 then
                    return MakeResult(
                        "blocked",
                        "Electro quest accepted. Find a Lightning Bolt in a dark cloud and return to Mad Scientist.",
                        Accepted
                    )
                end
                return MakeResult("blocked", "Electro quest was not accepted: " .. ServerValueText(Accepted), Accepted)
            elseif QuestState == 1 then
                return MakeResult(
                    "blocked",
                    "Electro quest is active: obtain the Lightning Bolt from a dark cloud, then return to Mad Scientist.",
                    QuestState
                )
            elseif QuestState == 3 then
                local Delivered, DeliverError = InvokeCommF("DeliverLightningBolt")
                if DeliverError then
                    return MakeResult("error", "Lightning Bolt delivery failed: " .. DeliverError)
                end
                if Delivered == 1 then
                    return MakeResult(
                        "blocked",
                        "Lightning Bolt delivered. Click Buy Electro again after speaking to Mad Scientist.",
                        Delivered
                    )
                end
                return MakeResult("blocked", "Could not deliver Lightning Bolt: " .. ServerValueText(Delivered), Delivered)
            elseif QuestState == 4 then
                local Delivered, DeliverError = InvokeCommF("DeliverLightningBolt")
                if DeliverError then
                    return MakeResult("error", "Lightning Bolt delivery failed: " .. DeliverError)
                end
                return MakeResult(
                    "blocked",
                    Delivered == 1 and "You already own Electro; the Lightning Bolt was delivered." or ServerValueText(Delivered),
                    Delivered
                )
            end
        end

        if Item.AccessCheck then
            local Access, AccessError = InvokeCommF(Item.AccessCheck)
            if AccessError then
                return MakeResult("error", "Access check failed: " .. AccessError)
            end
            if not Access then
                return MakeResult("blocked", "The server has not unlocked this teacher for your character yet.", Access)
            end
        end

        local CheckValue, CheckError = InvokeCommF(Item.Command, true)
        if CheckError then
            return MakeResult("error", "Purchase check failed: " .. CheckError)
        end

        if type(CheckValue) == "string" and CheckValue ~= "" and not IsCommFPathEcho(CheckValue) then
            return MakeResult("blocked", CheckValue, CheckValue)
        end

        if Item.TrialStart and CheckValue == 4 then
            local Started, StartError = InvokeCommF(Item.Command, "Start")
            if StartError then
                return MakeResult("error", "Could not start the trial: " .. StartError)
            end
            return MakeResult(
                "blocked",
                (Started == 1 or Started == true)
                    and "Trial accepted. Reach the Mansion within 30 seconds."
                    or ("Trial response: " .. ServerValueText(Started) .. "."),
                Started
            )
        end

        if Item.BlockOnCheckThree and CheckValue == 3 then
            return MakeResult(
                "blocked",
                Item.RequirementMessage or "The server says the fighting-style requirements are not met yet.",
                CheckValue
            )
        end

        local Purchased, PurchaseError = InvokeCommF(Item.Command)
        if PurchaseError then
            return MakeResult("error", "Purchase request failed: " .. PurchaseError)
        end

        task.wait(0.25)
        return InterpretPurchase(Item, Purchased, HadStyleBefore)
    end

    local ShopGroups = {
        {
            Name = "Haki",
            Subtitle = "Purchase combat abilities",
            Items = {
                {
                    Name = "Geppo",
                    Request = function()
                        local Value, ErrorMessage = InvokeCommF("BuyHaki", "Geppo")
                        if ErrorMessage then return MakeResult("error", ErrorMessage) end
                        return InterpretPurchase({Name = "Geppo"}, Value)
                    end,
                },
                {
                    Name = "Buso",
                    Request = function()
                        local Value, ErrorMessage = InvokeCommF("BuyHaki", "Buso")
                        if ErrorMessage then return MakeResult("error", ErrorMessage) end
                        return InterpretPurchase({Name = "Buso"}, Value)
                    end,
                },
                {
                    Name = "Soru",
                    Request = function()
                        local Value, ErrorMessage = InvokeCommF("BuyHaki", "Soru")
                        if ErrorMessage then return MakeResult("error", ErrorMessage) end
                        return InterpretPurchase({Name = "Soru"}, Value)
                    end,
                },
            },
        },
        {
            Name = "Fighting Styles",
            Subtitle = "Server-checked purchase requests",
            Items = {
                {
                    Name = "Dark Step",
                    ToolNames = {"Dark Step", "Black Leg"},
                    Command = "BuyBlackLeg",
                    NPC = "Dark Step Teacher",
                    ResultMessages = {
                        [0] = "Not enough Beli for Dark Step.",
                        [2] = "You already own Dark Step.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
                {
                    Name = "Electro",
                    ToolNames = {"Electro"},
                    Command = "BuyElectro",
                    NPC = "Mad Scientist",
                    GuideId = "SkyElectroTeacher",
                    ResultMessages = {
                        [0] = "You need a Lightning Bolt.",
                        [2] = "You already know Electro.",
                        [3] = "Not enough Beli for Electro.",
                        [4] = "You are still in combat.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
                {
                    Name = "Water Kung Fu",
                    ToolNames = {"Fishman Karate", "Water Kung Fu"},
                    Command = "BuyFishmanKarate",
                    NPC = "Water Kung-fu Teacher",
                    GuideId = "FishmanKarateTeacher",
                    AccessCheck = "CheckFishmanKarate",
                    ResultMessages = {
                        [0] = "Not enough Beli for Water Kung Fu.",
                        [2] = "You already own Water Kung Fu.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
                {
                    Name = "Dragon Claw",
                    ToolNames = {"Dragon Claw", "Dragon Breath"},
                    Request = function(Item)
                        local HadStyleBefore = HasStyleTool(Item)
                        local First, FirstError = InvokeCommF("BlackbeardReward", "DragonClaw", "1")
                        if FirstError then return MakeResult("error", FirstError) end
                        task.wait(0.15)
                        local Second, SecondError = InvokeCommF("BlackbeardReward", "DragonClaw", "2")
                        if SecondError then return MakeResult("error", SecondError) end
                        task.wait(0.25)
                        return InterpretPurchase(Item, Second, HadStyleBefore)
                    end,
                },
                {
                    Name = "Superhuman",
                    ToolNames = {"Superhuman"},
                    Command = "BuySuperhuman",
                    NPC = "Martial Arts Master",
                    BlockOnCheckThree = true,
                    RequirementMessage = "Superhuman requirements are not met. Check mastery on the four basic fighting styles.",
                    ResultMessages = {
                        [0] = "Not enough Beli for Superhuman.",
                        [2] = "You already own Superhuman.",
                        [3] = "You do not meet the Superhuman requirements yet.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
                {
                    Name = "Death Step",
                    ToolNames = {"Death Step"},
                    Command = "BuyDeathStep",
                    NPC = "Phoeyu, the Reformed",
                    BlockOnCheckThree = true,
                    RequirementMessage = "Death Step requirements are not met. Check the Library Key, mastery, and currency requirements.",
                    ResultMessages = {
                        [0] = "Not enough Beli or Fragments for Death Step.",
                        [2] = "You already own Death Step.",
                        [3] = "You do not meet the Death Step requirements yet.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
                {
                    Name = "Sharkman Karate",
                    ToolNames = {"Sharkman Karate"},
                    Command = "BuySharkmanKarate",
                    NPC = "Sharkman Teacher",
                    BlockOnCheckThree = true,
                    RequirementMessage = "Sharkman Karate requirements are not met. Check the Water Key and mastery requirements.",
                    ResultMessages = {
                        [0] = "Not enough Beli or Fragments for Sharkman Karate.",
                        [2] = "You already own Sharkman Karate.",
                        [3] = "You do not meet the Sharkman Karate requirements yet.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
                {
                    Name = "Electric Claw",
                    ToolNames = {"Electric Claw"},
                    Command = "BuyElectricClaw",
                    NPC = "Previous Hero",
                    BlockOnCheckThree = true,
                    TrialStart = true,
                    RequirementMessage = "Electric Claw requirements are not met yet.",
                    ResultMessages = {
                        [0] = "Not enough Beli or Fragments for Electric Claw.",
                        [2] = "You already own Electric Claw.",
                        [3] = "You do not meet the Electric Claw requirements yet.",
                        [4] = "Electric Claw trial is required.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
                {
                    Name = "Dragon Talon",
                    ToolNames = {"Dragon Talon"},
                    Command = "BuyDragonTalon",
                    NPC = "Uzoth",
                    DragonQuestHandshake = true,
                    BlockOnCheckThree = true,
                    RequirementMessage = "Dragon Talon requirements are not met. Check the Fire Essence and mastery requirements.",
                    ResultMessages = {
                        [0] = "Not enough Beli or Fragments for Dragon Talon.",
                        [2] = "You already own Dragon Talon.",
                        [3] = "You do not meet the Dragon Talon requirements yet.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
                {
                    Name = "Godhuman",
                    ToolNames = {"Godhuman"},
                    Command = "BuyGodhuman",
                    NPC = "Ancient Monk",
                    BlockOnCheckThree = true,
                    RequirementMessage = "Godhuman requirements are not met. Check mastery on the required fighting styles and materials.",
                    ResultMessages = {
                        [0] = "Not enough Beli or Fragments for Godhuman.",
                        [2] = "You already own Godhuman.",
                        [3] = "You do not meet the Godhuman requirements yet.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
                {
                    Name = "Sanguine Art",
                    ToolNames = {"Sanguine Art"},
                    Command = "BuySanguineArt",
                    NPC = "Shafi",
                    ResultMessages = {
                        [0] = "Not enough Beli or Fragments for Sanguine Art.",
                        [2] = "You already own Sanguine Art.",
                        [3] = "You do not meet the Sanguine Art requirements yet.",
                    },
                    Request = function(Item) return BuyStyle(Item) end,
                },
            },
        },
    }

    local Scroll = Create("ScrollingFrame", {
        Name = "ShopScroll",
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 1, -24),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Colors.Muted,
        Active = true,
    }, Page)

    Create("UIPadding", {
        PaddingRight = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 6),
    }, Scroll)

    Create("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, Scroll)

    local HEADER_HEIGHT = 44
    local ROW_HEIGHT = 46
    local ROW_BUTTON_HEIGHT = 42

    local function CreateShopGroup(GroupData, GroupIndex)
        local Items = GroupData.Items or {}
        local ItemsHeight = 8 + (#Items * ROW_HEIGHT)

        local Card = Create("Frame", {
            Name = GroupData.Name .. "Group",
            Size = UDim2.new(1, -6, 0, HEADER_HEIGHT),
            BackgroundColor3 = Colors.Panel,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            LayoutOrder = GroupIndex,
        }, Scroll)
        AddCorner(Card, 6)
        AddStroke(Card, Colors.Border, 0.35)

        local Header = Create("TextButton", {
            Name = "Header",
            Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
        }, Card)

        Create("TextLabel", {
            Position = UDim2.fromOffset(12, 5),
            Size = UDim2.new(1, -58, 0, 18),
            BackgroundTransparency = 1,
            Text = GroupData.Name,
            TextColor3 = Colors.Text,
            TextSize = 12,
            Font = Enum.Font.GothamSemibold,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, Header)

        Create("TextLabel", {
            Position = UDim2.fromOffset(12, 23),
            Size = UDim2.new(1, -58, 0, 14),
            BackgroundTransparency = 1,
            Text = GroupData.Subtitle or (tostring(#Items) .. " items"),
            TextColor3 = Colors.Muted,
            TextSize = 9,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, Header)

        local Indicator = Create("TextLabel", {
            Position = UDim2.new(1, -38, 0, 0),
            Size = UDim2.fromOffset(26, HEADER_HEIGHT),
            BackgroundTransparency = 1,
            Text = "+",
            TextColor3 = Colors.Muted,
            TextSize = 16,
            Font = Enum.Font.GothamMedium,
        }, Header)

        local ItemsFrame = Create("Frame", {
            Name = "Items",
            Position = UDim2.fromOffset(0, HEADER_HEIGHT),
            Size = UDim2.new(1, 0, 0, ItemsHeight),
            BackgroundTransparency = 1,
            Visible = false,
        }, Card)

        local Expanded = false
        local function SetExpanded(Value)
            Expanded = Value == true
            ItemsFrame.Visible = Expanded
            Indicator.Text = Expanded and "−" or "+"
            Card.Size = UDim2.new(
                1,
                -6,
                0,
                HEADER_HEIGHT + (Expanded and ItemsHeight or 0)
            )
        end

        Header.MouseButton1Click:Connect(function()
            SetExpanded(not Expanded)
        end)

        for ItemIndex, Item in ipairs(Items) do
            local DefaultText = "Buy " .. Item.Name
            local OptionButton = Create("TextButton", {
                Name = "Buy" .. Item.Name,
                Position = UDim2.fromOffset(8, 4 + ((ItemIndex - 1) * ROW_HEIGHT)),
                Size = UDim2.new(1, -16, 0, ROW_BUTTON_HEIGHT),
                BackgroundColor3 = Colors.PanelHover,
                BorderSizePixel = 0,
                Text = DefaultText,
                TextColor3 = Colors.Text,
                TextSize = 9,
                TextWrapped = true,
                Font = Enum.Font.GothamSemibold,
                AutoButtonColor = true,
            }, ItemsFrame)
            AddCorner(OptionButton, 5)
            AddStroke(OptionButton, Colors.Border, 0.4)

            local Requesting = false
            OptionButton.MouseButton1Click:Connect(function()
                if Requesting then
                    return
                end

                Requesting = true
                OptionButton.Text = "Checking..."
                OptionButton.AutoButtonColor = false

                task.spawn(function()
                    local Success, Result = pcall(Item.Request, Item)
                    local Message
                    local Kind

                    if not Success then
                        Message = "Local error: " .. tostring(Result)
                        Kind = "error"
                        warn("[BF Control] Shop request failed for " .. Item.Name .. ": " .. tostring(Result))
                    elseif type(Result) == "table" and Result.Message then
                        Message = Result.Message
                        Kind = Result.Kind
                    else
                        Message = ServerValueText(Result)
                        Kind = "unknown"
                    end

                    OptionButton.Text = Message
                    OptionButton.TextColor3 = Kind == "success" and Colors.Text or Colors.Muted

                    task.wait(4)
                    if OptionButton.Parent then
                        OptionButton.Text = DefaultText
                        OptionButton.TextColor3 = Colors.Text
                        OptionButton.AutoButtonColor = true
                    end
                    Requesting = false
                end)
            end)
        end
    end

    for Index, GroupData in ipairs(ShopGroups) do
        CreateShopGroup(GroupData, Index)
    end
end
