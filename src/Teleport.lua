-- Blox Fruits | Island Teleport
-- Uses shared Movement for normal islands and the Submarine Worker server route for Submerged Island.

return function(Context)
    local ReplicatedStorage = Context.ReplicatedStorage
    local Workspace = Context.Workspace
    local Movement = Context.Movement
    local UI = Context.UI
    local Create = UI.Create
    local AddCorner = UI.AddCorner
    local AddStroke = UI.AddStroke
    local Colors = UI.Colors
    local Page = UI.TeleportPage

    local SeaId = Movement.GetSeaId()
    local IslandsBySea = {
        [1] = {
            {Name = "Starter Island", Position = Vector3.new(1093, 16, 1310)},
            {Name = "Middle Town", Position = Vector3.new(-688, 15, 1585)},
            {Name = "Jungle", Position = Vector3.new(-1613, 37, 152)},
            {Name = "Pirate Village", Position = Vector3.new(-1152, 5, 3826)},
            {Name = "Desert", Position = Vector3.new(903, 20, 4393)},
            {Name = "Frozen Village", Position = Vector3.new(1510, 88, -5765)},
            {Name = "Marine Fortress", Position = Vector3.new(-4851, 25, 4332)},
            {Name = "Skylands", Position = Vector3.new(-4851, 800, -2561)},
            {Name = "Prison", Position = Vector3.new(4875, 6, 735)},
            {Name = "Colosseum", Position = Vector3.new(-1428, 8, -2867)},
            {Name = "Magma Village", Position = Vector3.new(-5312, 12, 8531)},
            {Name = "Fountain City", Position = Vector3.new(5259, 40, 4711)},
        },
        [2] = {
            {Name = "Kingdom of Rose", Position = Vector3.new(-2247, 73, -1671)},
            {Name = "Green Zone", Position = Vector3.new(-2448, 8, -3208)},
            {Name = "Graveyard", Position = Vector3.new(-5434, 12, -793)},
            {Name = "Snow Mountain", Position = Vector3.new(609, 400, -5258)},
            {Name = "Hot and Cold", Position = Vector3.new(-6224, 16, -4902)},
            {Name = "Cursed Ship", Position = Vector3.new(916, 40, -5574)},
            {Name = "Ice Castle", Position = Vector3.new(6170, 290, -6734)},
            {Name = "Forgotten Island", Position = Vector3.new(-3053, 240, -10112)},
            {Name = "Mansion", Position = Vector3.new(-4607, 86, 4187)},
        },
        [3] = {
            {Name = "Port Town", Position = Vector3.new(-334, 14, 5300)},
            {Name = "Hydra Island", Position = Vector3.new(5756, 610, -282)},
            {Name = "Great Tree", Position = Vector3.new(2681, 1682, -7190)},
            {Name = "Floating Turtle", Position = Vector3.new(-12528, 332, -8658)},
            {Name = "Mansion", Position = Vector3.new(-12471, 374, -7551)},
            {Name = "Castle on the Sea", Position = Vector3.new(-5073, 315, -3153)},
            {Name = "Haunted Castle", Position = Vector3.new(-9517, 142, 5528)},
            {Name = "Peanut Island", Position = Vector3.new(-2062, 50, -10232)},
            {Name = "Ice Cream Island", Position = Vector3.new(-902, 79, -10988)},
            {Name = "Cake Island", Position = Vector3.new(-1897, 14, -11576)},
            {Name = "Candy Cane Island", Position = Vector3.new(-1038, 10, -14076)},
            {Name = "Tiki Outpost", Position = Vector3.new(-16224, 9, 439)},
            {Name = "Submerged Island", Special = "SubmergedIsland"},
        },
    }

    -- Provisional name mapping: landing position is checked after every remote call.
    -- A wrong/unavailable portal never counts as success; shared tween is the fallback.
    local PortalNameByIsland = {
        ["Tiki Outpost"] = "MapTeleportA",
        ["Mansion"] = "MapTeleportB",
        ["Hydra Island"] = "MapTeleportC",
    }

    local Islands = IslandsBySea[SeaId] or {}
    local SelectedIndex = 1
    local IsBusy = false

    local Card = Create("Frame", {
        Name = "IslandTeleportCard",
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 294),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(Card, 7)
    AddStroke(Card, Colors.Border, 0.35)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 10),
        Size = UDim2.new(1, -24, 0, 20),
        BackgroundTransparency = 1,
        Text = "Teleport to Island",
        TextColor3 = Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    Create("TextLabel", {
        Position = UDim2.new(1, -92, 0, 10),
        Size = UDim2.fromOffset(80, 20),
        BackgroundTransparency = 1,
        Text = SeaId and ("Sea " .. tostring(SeaId)) or "Unknown Sea",
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, Card)

    local DropdownButton = Create("TextButton", {
        Name = "IslandDropdown",
        Position = UDim2.fromOffset(12, 40),
        Size = UDim2.new(1, -24, 0, 34),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        Text = Islands[SelectedIndex] and Islands[SelectedIndex].Name or "No islands available",
        TextColor3 = Colors.Text,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        AutoButtonColor = true,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)
    AddCorner(DropdownButton, 5)
    AddStroke(DropdownButton, Colors.Border, 0.25)

    local DropdownList = Create("ScrollingFrame", {
        Name = "IslandOptions",
        Position = UDim2.fromOffset(12, 78),
        Size = UDim2.new(1, -24, 0, 142),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        Visible = false,
        Active = true,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Colors.Muted,
    }, Card)
    AddCorner(DropdownList, 5)
    AddStroke(DropdownList, Colors.Border, 0.25)

    Create("UIPadding", {
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 4),
    }, DropdownList)
    Create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 3),
    }, DropdownList)

    for Index, Island in ipairs(Islands) do
        local Option = Create("TextButton", {
            Name = "IslandOption" .. tostring(Index),
            LayoutOrder = Index,
            Size = UDim2.new(1, -4, 0, 27),
            BackgroundColor3 = Colors.Panel,
            BorderSizePixel = 0,
            Text = Island.Name,
            TextColor3 = Colors.Text,
            TextSize = 10,
            Font = Enum.Font.Gotham,
            AutoButtonColor = true,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, DropdownList)
        AddCorner(Option, 4)
        Option.MouseButton1Click:Connect(function()
            if IsBusy then return end
            SelectedIndex = Index
            DropdownButton.Text = Island.Name
            DropdownList.Visible = false
        end)
    end

    DropdownButton.MouseButton1Click:Connect(function()
        if not IsBusy and #Islands > 0 then
            DropdownList.Visible = not DropdownList.Visible
        end
    end)

    local TweenButton = Create("TextButton", {
        Name = "TweenToIsland",
        Position = UDim2.fromOffset(12, 230),
        Size = UDim2.new(1, -24, 0, 36),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Tween",
        TextColor3 = Colors.Text,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = #Islands > 0,
        Active = #Islands > 0,
    }, Card)
    AddCorner(TweenButton, 5)
    AddStroke(TweenButton, Colors.Border, 0.3)

    local StatusLabel = Create("TextLabel", {
        Name = "TeleportStatus",
        Position = UDim2.fromOffset(12, 270),
        Size = UDim2.new(1, -24, 0, 16),
        BackgroundTransparency = 1,
        Text = SeaId and "Select an island, then press Tween." or "This place is not mapped to Sea 1, Sea 2, or Sea 3.",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, Card)

    local function SetStatus(Message, IsError)
        StatusLabel.Text = tostring(Message)
        StatusLabel.TextColor3 = IsError and Color3.fromRGB(226, 150, 150) or Colors.Muted
    end

    local function GetCastlePortal(IslandName)
        local PortalName = PortalNameByIsland[IslandName]
        if not PortalName then return nil end
        local Map = Workspace:FindFirstChild("Map")
        local BoatCastle = Map and Map:FindFirstChild("Boat Castle")
        return BoatCastle and BoatCastle:FindFirstChild(PortalName) or nil
    end

    local function WaitForDestination(Target, Timeout)
        local Deadline = os.clock() + (Timeout or 5)
        repeat
            local Root = Movement.GetRoot()
            if Root and (Root.Position - Target).Magnitude <= 1400 then
                return true
            end
            task.wait(0.15)
        until os.clock() >= Deadline
        return false
    end

    local function FindSubmarineWorker()
        local NPCFolder = Workspace:FindFirstChild("NPCs")
        return NPCFolder and NPCFolder:FindFirstChild("Submarine Worker") or nil
    end

    local function WaitForSubmarineWorker(Timeout)
        local Deadline = os.clock() + (Timeout or 10)
        repeat
            local Worker = FindSubmarineWorker()
            if Worker then
                return Worker
            end
            task.wait(0.2)
        until os.clock() >= Deadline
        return nil
    end

    local function WaitForSubmergedArrival(Origin, Timeout)
        local Deadline = os.clock() + (Timeout or 12)
        repeat
            local Root = Movement.GetRoot()
            if Root
                and Root.Position.Y < -10
                and (Root.Position - Origin).Magnitude > 70
            then
                return true
            end
            task.wait(0.2)
        until os.clock() >= Deadline
        return false
    end

    local function TrySubmergedIslandTravel()
        if SeaId ~= 3 then
            return false, "Submerged Island is only available in Sea 3."
        end

        local Root = Movement.GetRoot()
        if not Root then
            return false, "Character is unavailable."
        end
        if Root.Position.Y < -10 then
            return true, "Already below sea level."
        end

        local TikiOutpost
        for _, Candidate in ipairs(Islands) do
            if Candidate.Name == "Tiki Outpost" then
                TikiOutpost = Candidate
                break
            end
        end
        if not TikiOutpost then
            return false, "Tiki Outpost destination is missing."
        end

        SetStatus("Traveling to Tiki Outpost...", false)
        local ReachedTiki, TikiError = Movement.MoveTo(TikiOutpost.Position, 300, false)
        if not ReachedTiki then
            return false, TikiError or "Could not reach Tiki Outpost."
        end

        local Worker = WaitForSubmarineWorker(10)
        if not Worker then
            return false, "Submarine Worker did not load at Tiki Outpost."
        end

        local WorkerRoot = Worker:FindFirstChild("HumanoidRootPart")
            or Worker.PrimaryPart
            or Worker:FindFirstChildWhichIsA("BasePart", true)
        if not WorkerRoot then
            return false, "Submarine Worker has no usable position."
        end

        SetStatus("Approaching Submarine Worker...", false)
        local Approached, ApproachError = Movement.MoveTo(
            WorkerRoot.Position + Vector3.new(0, 0, 5),
            300,
            false
        )
        if not Approached then
            return false, ApproachError or "Could not approach Submarine Worker."
        end

        local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local OnTalkToNPC = Remotes and Remotes:FindFirstChild("OnTalkToNPC")
        local Modules = ReplicatedStorage:FindFirstChild("Modules")
        local Net = Modules and Modules:FindFirstChild("Net")
        local RF = Net and Net:FindFirstChild("RF")
        local SubmarineWorkerSpeak = RF and RF:FindFirstChild("SubmarineWorkerSpeak")

        if not OnTalkToNPC or not OnTalkToNPC:IsA("RemoteEvent") then
            return false, "OnTalkToNPC remote is unavailable."
        end
        if not SubmarineWorkerSpeak or not SubmarineWorkerSpeak:IsA("RemoteFunction") then
            return false, "SubmarineWorkerSpeak RemoteFunction is unavailable."
        end

        local TalkSuccess, TalkError = pcall(function()
            OnTalkToNPC:FireServer(Worker)
        end)
        if not TalkSuccess then
            return false, "Could not open Submarine Worker interaction: " .. tostring(TalkError)
        end

        task.wait(0.2)
        Root = Movement.GetRoot()
        if not Root then
            return false, "Character disappeared before submarine travel."
        end
        local Origin = Root.Position

        SetStatus("Requesting Submerged Island travel...", false)
        local CallSuccess, CallResult = pcall(function()
            return SubmarineWorkerSpeak:InvokeServer("TravelToSubmergedIsland")
        end)
        if not CallSuccess then
            return false, "Submarine travel remote failed: " .. tostring(CallResult)
        end

        if WaitForSubmergedArrival(Origin, 12) then
            return true, "Submerged Island arrival verified."
        end

        return false, "Travel was not completed. The server may require Tyrant of the Skies to be defeated."
    end

    local function TryCastlePortal(Island)
        if SeaId ~= 3 then return false end
        local Portal = GetCastlePortal(Island.Name)
        if not Portal or not Portal:IsA("Model") then return false end

        local Modules = ReplicatedStorage:FindFirstChild("Modules")
        local Net = Modules and Modules:FindFirstChild("Net")
        local RF = Net and Net:FindFirstChild("RF")
        local Remote = RF and RF:FindFirstChild("BoatCastleTeleporters")
        if not Remote or not Remote:IsA("RemoteFunction") then
            return false
        end

        local PortalCFrame
        local PivotSuccess = pcall(function()
            PortalCFrame = Portal:GetPivot()
        end)
        if not PivotSuccess or not PortalCFrame then return false end

        SetStatus("Moving to Castle portal: " .. Island.Name, false)
        local Approached = Movement.MoveTo(
            PortalCFrame.Position + Vector3.new(0, 5, 0),
            300,
            false,
            true
        )
        if not Approached then return false end

        local CallSuccess, CallError = pcall(function()
            Remote:InvokeServer("InitiateTeleport", Portal)
        end)
        if not CallSuccess then
            warn("[BF Control] Castle portal request failed: " .. tostring(CallError))
            return false
        end
        return WaitForDestination(Island.Position, 5)
    end

    TweenButton.MouseButton1Click:Connect(function()
        if IsBusy then return end
        local Island = Islands[SelectedIndex]
        if not Island then
            SetStatus("No destination is available for this Sea.", true)
            return
        end

        IsBusy = true
        DropdownList.Visible = false
        TweenButton.Text = "Tweening..."
        TweenButton.AutoButtonColor = false

        task.spawn(function()
            local Success, Result, Detail = pcall(function()
                if Movement.GetRoot() == nil then
                    return false, "Character is unavailable."
                end
                if Island.Special == "SubmergedIsland" then
                    return TrySubmergedIslandTravel()
                end

                if TryCastlePortal(Island) then
                    return true, "Portal arrival verified."
                end

                SetStatus("Using shared TweenService movement...", false)
                local Moved, MoveError = Movement.MoveTo(Island.Position, 300, false)
                if not Moved then
                    return false, MoveError or "Movement was cancelled or rejected."
                end
                return true, "Arrived near " .. Island.Name .. "."
            end)

            if Success and Result == true then
                SetStatus(Detail or ("Arrived near " .. Island.Name .. "."), false)
            elseif Success then
                SetStatus(tostring(Detail or Result), true)
            else
                SetStatus("Teleport error: " .. tostring(Result), true)
                warn("[BF Control] Island teleport failed: " .. tostring(Result))
            end

            IsBusy = false
            TweenButton.Text = "Tween"
            TweenButton.AutoButtonColor = #Islands > 0
        end)
    end)
end
