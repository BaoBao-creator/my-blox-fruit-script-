-- Blox Fruits | Raid Instant Kill
-- Uses the client-side Humanoid.Health behavior confirmed by the user in a live test.
-- Runs only while a Raid is active and only for NPCs assigned to the current Raid island.

return function(Context)
    local State = Context.State
    local Generation = Context.Generation
    local LocalPlayer = Context.LocalPlayer
    local ReplicatedStorage = Context.ReplicatedStorage
    local Workspace = Context.Workspace or workspace
    local Enemies = Context.Enemies or Workspace:FindFirstChild("Enemies")
    local UI = Context.UI
    local Page = UI and UI.RaidPage

    assert(Page, "RaidPage is unavailable.")

    local RAID_ISLAND_RADIUS = 1050
    local RAID_MARKER_MAX_DISTANCE = 4200
    local SCAN_INTERVAL = 0.12

    local Enabled = false
    local WorkerToken = 0
    local RaidEventState = nil
    local StatusLabel
    local ToggleButton
    local LastStatus = ""

    local function SetStatus(Message)
        Message = tostring(Message)
        if StatusLabel and StatusLabel.Parent and Message ~= LastStatus then
            LastStatus = Message
            StatusLabel.Text = Message
        end
    end

    local function UpdateButton()
        if not ToggleButton or not ToggleButton.Parent then
            return
        end

        ToggleButton.Text = Enabled and "Instant Kill: ON" or "Instant Kill: OFF"
        ToggleButton.TextColor3 = Enabled and UI.Colors.Text or UI.Colors.Muted
        ToggleButton.BackgroundColor3 = Enabled
            and Color3.fromRGB(65, 78, 70)
            or UI.Colors.PanelHover
    end

    local function GetCharacterRoot()
        local Character = LocalPlayer.Character
        return Character and Character:FindFirstChild("HumanoidRootPart")
    end

    local function GetWorldPosition(Value)
        if not Value then
            return nil
        end

        if Value:IsA("BasePart") then
            return Value.Position
        end

        if Value:IsA("Attachment") then
            return Value.WorldPosition
        end

        local Ok, Pivot = pcall(function()
            return Value:GetPivot()
        end)
        if Ok and Pivot then
            return Pivot.Position
        end

        local Part = Value:FindFirstChildWhichIsA("BasePart", true)
        return Part and Part.Position or nil
    end

    local function IsRaidTimerVisible()
        local PlayerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local MainGui = PlayerGui and PlayerGui:FindFirstChild("Main")
        local Timer = MainGui and MainGui:FindFirstChild("Timer")
        return Timer ~= nil and Timer.Visible == true
    end

    local function IsRaidActive()
        if RaidEventState ~= nil then
            return RaidEventState
        end

        return IsRaidTimerVisible()
    end

    local function GetRaidMarkers(PlayerRoot)
        local WorldOrigin = Workspace:FindFirstChild("_WorldOrigin")
        local Locations = WorldOrigin and WorldOrigin:FindFirstChild("Locations")
        if not Locations or not PlayerRoot then
            return {}
        end

        local Markers = {}
        for _, Marker in ipairs(Locations:GetChildren()) do
            local Index = tonumber(Marker.Name:match("^Island (%d+)$"))
            if Index then
                local Position = GetWorldPosition(Marker)
                if Position then
                    local Distance = (Position - PlayerRoot.Position).Magnitude
                    if Distance <= RAID_MARKER_MAX_DISTANCE then
                        Markers[#Markers + 1] = {
                            Instance = Marker,
                            Name = Marker.Name,
                            Index = Index,
                            Position = Position,
                            Distance = Distance,
                            Count = 0,
                        }
                    end
                end
            end
        end

        table.sort(Markers, function(A, B)
            return A.Index < B.Index
        end)

        return Markers
    end

    local function GetEnemyParts(Model)
        if not Model or not Model:IsA("Model") then
            return nil, nil
        end

        local Humanoid = Model:FindFirstChildOfClass("Humanoid")
        local Root = Model:FindFirstChild("HumanoidRootPart")
            or Model.PrimaryPart
            or (Humanoid and Humanoid.RootPart)

        if not Humanoid or Humanoid.Health <= 0 or not Root then
            return nil, nil
        end

        return Humanoid, Root
    end

    local function CollectCurrentRaidTargets()
        local PlayerRoot = GetCharacterRoot()
        if not PlayerRoot or not Enemies then
            return nil, {}
        end

        local Markers = GetRaidMarkers(PlayerRoot)
        if #Markers == 0 then
            return nil, {}
        end

        local Candidates = {}
        for _, Model in ipairs(Enemies:GetChildren()) do
            local Humanoid, EnemyRoot = GetEnemyParts(Model)
            if Humanoid and EnemyRoot then
                local NearestMarker
                local NearestDistance = math.huge

                for _, Marker in ipairs(Markers) do
                    local Distance = (EnemyRoot.Position - Marker.Position).Magnitude
                    if Distance < NearestDistance then
                        NearestMarker = Marker
                        NearestDistance = Distance
                    end
                end

                if NearestMarker and NearestDistance <= RAID_ISLAND_RADIUS then
                    NearestMarker.Count = NearestMarker.Count + 1
                    Candidates[#Candidates + 1] = {
                        Model = Model,
                        Humanoid = Humanoid,
                        Marker = NearestMarker,
                    }
                end
            end
        end

        local ActiveIsland
        for _, Marker in ipairs(Markers) do
            if Marker.Count > 0 and (
                not ActiveIsland
                or Marker.Distance < ActiveIsland.Distance
                or (Marker.Distance == ActiveIsland.Distance and Marker.Count > ActiveIsland.Count)
            ) then
                ActiveIsland = Marker
            end
        end

        if not ActiveIsland then
            return nil, {}
        end

        local Targets = {}
        for _, Candidate in ipairs(Candidates) do
            if Candidate.Marker.Instance == ActiveIsland.Instance then
                Targets[#Targets + 1] = Candidate
            end
        end

        return ActiveIsland, Targets
    end

    local function KillCurrentRaidWave()
        if not Enabled or not IsRaidActive() then
            return nil, 0
        end

        local ActiveIsland, Targets = CollectCurrentRaidTargets()
        if not ActiveIsland then
            return nil, 0
        end

        local Processed = 0
        for _, Target in ipairs(Targets) do
            if not Enabled then
                break
            end

            local Model = Target.Model
            local Humanoid = Target.Humanoid
            if Model.Parent == Enemies and Humanoid.Parent and Humanoid.Health > 0 then
                local Ok = pcall(function()
                    Humanoid.Health = 0
                end)

                if Ok and Humanoid.Health <= 0 then
                    Processed = Processed + 1
                end
            end
        end

        return ActiveIsland, Processed
    end

    local function IsCurrentGeneration()
        return State.Generation == Generation
            and UI.ScreenGui
            and UI.ScreenGui.Parent ~= nil
    end

    local function SetInstantKill(Value)
        local ShouldEnable = Value == true
        if Enabled == ShouldEnable then
            UpdateButton()
            return
        end

        Enabled = ShouldEnable
        WorkerToken = WorkerToken + 1
        State.RaidInstantKillEnabled = Enabled
        UpdateButton()

        if not Enabled then
            SetStatus("OFF • Không xử lý NPC.")
            return
        end

        SetStatus("ON • Đang chờ Raid bắt đầu...")
        local Token = WorkerToken

        task.spawn(function()
            local LastStatusAt = 0

            while Enabled
                and WorkerToken == Token
                and IsCurrentGeneration() do
                if not IsRaidActive() then
                    SetStatus("ON • Đang chờ Raid bắt đầu...")
                else
                    local Island, Processed = KillCurrentRaidWave()
                    if Island then
                        if Processed > 0 or os.clock() - LastStatusAt >= 1 then
                            SetStatus("Raid active • " .. Island.Name
                                .. " • xử lý HP của " .. tostring(Processed) .. " NPC.")
                            LastStatusAt = os.clock()
                        end
                    elseif os.clock() - LastStatusAt >= 1 then
                        SetStatus("Raid active • đang chờ NPC hoặc marker của đảo Raid...")
                        LastStatusAt = os.clock()
                    end
                end

                task.wait(SCAN_INTERVAL)
            end
        end)
    end

    -- UI ---------------------------------------------------------------------
    local Card = UI.Create("Frame", {
        Name = "RaidInstantKillCard",
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 142),
        BackgroundColor3 = UI.Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    UI.AddCorner(Card, 6)
    UI.AddStroke(Card, UI.Colors.Border, 0.35)

    UI.Create("TextLabel", {
        Position = UDim2.fromOffset(12, 9),
        Size = UDim2.new(1, -24, 0, 20),
        BackgroundTransparency = 1,
        Text = "RAID INSTANT KILL",
        TextColor3 = UI.Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Card)

    ToggleButton = UI.Create("TextButton", {
        Name = "RaidInstantKillToggle",
        Position = UDim2.fromOffset(12, 36),
        Size = UDim2.new(1, -24, 0, 32),
        BackgroundColor3 = UI.Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Instant Kill: OFF",
        TextColor3 = UI.Colors.Muted,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Card)
    UI.AddCorner(ToggleButton, 5)
    UI.AddStroke(ToggleButton, UI.Colors.Border, 0.3)

    StatusLabel = UI.Create("TextLabel", {
        Name = "RaidInstantKillStatus",
        Position = UDim2.fromOffset(12, 77),
        Size = UDim2.new(1, -24, 0, 49),
        BackgroundTransparency = 1,
        Text = "OFF • Không xử lý NPC.",
        TextColor3 = UI.Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, Card)

    ToggleButton.MouseButton1Click:Connect(function()
        SetInstantKill(not Enabled)
    end)

    -- Raid state is taken from the Raids RemoteEvent; the visible timer is a fallback.
    local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local RaidRemote = Remotes and Remotes:FindFirstChild("Raids")
    if RaidRemote and RaidRemote:IsA("RemoteEvent") then
        local Connection = RaidRemote.OnClientEvent:Connect(function(Kind)
            if not IsCurrentGeneration() then
                return
            end

            if Kind == "StartTimer" then
                RaidEventState = true
                SetStatus(Enabled and "Raid started • scanning current island..." or "Raid started • Instant Kill is OFF.")
            elseif Kind == "Finished" then
                RaidEventState = false
                SetStatus("Raid finished • waiting for the next Raid.")
            end
        end)

        if type(Context.KeepUIConnection) == "function" then
            Context.KeepUIConnection(Connection)
        end
    end

    -- New wave NPCs are handled immediately; the scan loop remains as a fallback.
    if Enemies then
        local Connection = Enemies.ChildAdded:Connect(function()
            if not Enabled or not IsCurrentGeneration() or not IsRaidActive() then
                return
            end

            task.delay(0.08, function()
                if Enabled and IsCurrentGeneration() then
                    KillCurrentRaidWave()
                end
            end)
        end)

        if type(Context.KeepUIConnection) == "function" then
            Context.KeepUIConnection(Connection)
        end
    end

    local function StopRaid()
        SetInstantKill(false)
        State.RaidInstantKillEnabled = false
    end

    State.StopRaid = StopRaid
    UpdateButton()

    return {
        SetInstantKill = SetInstantKill,
        IsRaidActive = IsRaidActive,
        Stop = StopRaid,
    }
end
