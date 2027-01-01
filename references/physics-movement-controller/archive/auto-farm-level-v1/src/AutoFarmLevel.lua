-- Blox Fruits | Auto Farm Level

return function(Context)
    local Config = Context.Config
    local State = Context.State
    local Generation = Context.Generation
    local LocalPlayer = Context.LocalPlayer
    local ReplicatedStorage = Context.ReplicatedStorage
    local CommF = Context.CommF

    local UI = Context.UI
    local Create = UI.Create
    local AddCorner = UI.AddCorner
    local Colors = UI.Colors
    local Page = UI.AutoFarmPage

    local Movement = Context.Movement
    local EnemyUtils = Context.EnemyUtils
    local Bring = Context.Bring
    local QuestData = Context.QuestData

    Config.AutoFarmEnabled = false
    Config.AutoFarmBringEnabled = false
    State.AutoFarmAttackEnabled = false
    State.AutoFarmTargetName = nil

    local FarmCard = Create("Frame", {
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 58),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(FarmCard, 6)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 7),
        Size = UDim2.new(1, -100, 0, 22),
        BackgroundTransparency = 1,
        Text = "Auto Farm Level",
        TextColor3 = Colors.Text,
        TextSize = 13,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, FarmCard)

    local FarmToggleButton = Create("TextButton", {
        Position = UDim2.new(1, -72, 0.5, -14),
        Size = UDim2.fromOffset(60, 28),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "OFF",
        TextColor3 = Colors.Muted,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, FarmCard)
    AddCorner(FarmToggleButton, 5)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 30),
        Size = UDim2.new(1, -100, 0, 17),
        BackgroundTransparency = 1,
        Text = "Choose quest by current level",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, FarmCard)

    local BringCard = Create("Frame", {
        Position = UDim2.fromOffset(12, 82),
        Size = UDim2.new(1, -24, 0, 58),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(BringCard, 6)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 7),
        Size = UDim2.new(1, -100, 0, 22),
        BackgroundTransparency = 1,
        Text = "Bring matching mobs",
        TextColor3 = Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, BringCard)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 30),
        Size = UDim2.new(1, -100, 0, 17),
        BackgroundTransparency = 1,
        Text = "Group matching mobs around the target",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, BringCard)

    local BringToggleButton = Create("TextButton", {
        Position = UDim2.new(1, -72, 0.5, -14),
        Size = UDim2.fromOffset(60, 28),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "OFF",
        TextColor3 = Colors.Muted,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, BringCard)
    AddCorner(BringToggleButton, 5)

    local StatusCard = Create("Frame", {
        Position = UDim2.fromOffset(12, 152),
        Size = UDim2.new(1, -24, 0, 118),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(StatusCard, 6)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -24, 0, 18),
        BackgroundTransparency = 1,
        Text = "FARM STATUS",
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, StatusCard)

    local StatusLabel = Create("TextLabel", {
        Position = UDim2.fromOffset(12, 30),
        Size = UDim2.new(1, -24, 0, 21),
        BackgroundTransparency = 1,
        Text = "OFF",
        TextColor3 = Colors.Text,
        TextSize = 11,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, StatusCard)

    local QuestLabel = Create("TextLabel", {
        Position = UDim2.fromOffset(12, 55),
        Size = UDim2.new(1, -24, 0, 52),
        BackgroundTransparency = 1,
        Text = "Quest: -",
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, StatusCard)

    local function SetStatus(Text, IsError)
        StatusLabel.Text = tostring(Text)
        StatusLabel.TextColor3 = IsError
            and Color3.fromRGB(225, 135, 135)
            or Colors.Text
    end

    local function SetQuestLabel(Target)
        if not Target then
            QuestLabel.Text = "Quest: -"
            return
        end

        QuestLabel.Text = string.format(
            "Lv. %d+  •  %s\n%s  /  %d",
            Target.Min,
            Target.Title,
            Target.Mob,
            Target.Count
        )
    end

    local function RefreshFarmToggle()
        FarmToggleButton.Text = Config.AutoFarmEnabled and "ON" or "OFF"
        FarmToggleButton.TextColor3 = Config.AutoFarmEnabled and Colors.Text or Colors.Muted
        FarmToggleButton.BackgroundColor3 = Config.AutoFarmEnabled
            and Color3.fromRGB(70, 73, 80)
            or Colors.PanelHover
    end

    local function RefreshBringToggle()
        BringToggleButton.Text = Config.AutoFarmBringEnabled and "ON" or "OFF"
        BringToggleButton.TextColor3 = Config.AutoFarmBringEnabled and Colors.Text or Colors.Muted
        BringToggleButton.BackgroundColor3 = Config.AutoFarmBringEnabled
            and Color3.fromRGB(70, 73, 80)
            or Colors.PanelHover
    end

    local ActiveAnchor = nil
    local ActiveHoverY = nil
    local BossProbe = nil
    local UnavailableBosses = {}
    local OriginalFastAttackEnabled = nil

    local function SetFarmAttack(Enabled, MobName)
        State.AutoFarmAttackEnabled = Enabled == true
        State.AutoFarmTargetName = Enabled and MobName or nil
    end

    local function SetFastAttackEnabled(Enabled)
        if type(State.SetFastAttackEnabled) == "function" then
            State.SetFastAttackEnabled(Enabled == true)
        else
            Config.Enabled = Enabled == true
        end
    end

    local function BeginFarmFastAttack()
        if OriginalFastAttackEnabled ~= nil then return end
        OriginalFastAttackEnabled = Config.Enabled == true
        if not OriginalFastAttackEnabled then
            SetFastAttackEnabled(true)
        end
    end

    local function EndFarmFastAttack()
        if OriginalFastAttackEnabled == nil then return end
        if not OriginalFastAttackEnabled then
            SetFastAttackEnabled(false)
        end
        OriginalFastAttackEnabled = nil
    end

    FarmToggleButton.MouseButton1Click:Connect(function()
        Config.AutoFarmEnabled = not Config.AutoFarmEnabled
        RefreshFarmToggle()

        if not Config.AutoFarmEnabled then
            Movement.Stop()
            ActiveAnchor = nil
            ActiveHoverY = nil
            BossProbe = nil
            SetFarmAttack(false)
            EndFarmFastAttack()
            SetStatus("OFF")
            SetQuestLabel(nil)
        else
            BeginFarmFastAttack()
            SetStatus("STARTING")
        end
    end)

    BringToggleButton.MouseButton1Click:Connect(function()
        Config.AutoFarmBringEnabled = not Config.AutoFarmBringEnabled
        RefreshBringToggle()
    end)

    RefreshFarmToggle()
    RefreshBringToggle()

    local ActiveQuestSnapshot = nil
    local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local QuestUpdate = Remotes and Remotes:FindFirstChild("QuestUpdate")

    if QuestUpdate and QuestUpdate:IsA("RemoteEvent") then
        local Connection = QuestUpdate.OnClientEvent:Connect(function(Data)
            ActiveQuestSnapshot = Data
        end)

        if type(Context.KeepUIConnection) == "function" then
            Context.KeepUIConnection(Connection)
        end
    end

    local function GetLevel()
        local Data = LocalPlayer:FindFirstChild("Data")
        local Level = Data and Data:FindFirstChild("Level")
        return Level and tonumber(Level.Value) or nil
    end

    local function ReadActiveQuest()
        local PlayerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local MainGui = PlayerGui and PlayerGui:FindFirstChild("Main")
        local QuestFrame = MainGui and MainGui:FindFirstChild("Quest")

        -- A cached QuestUpdate packet must not keep an already hidden quest active.
        if QuestFrame and not QuestFrame.Visible then
            return nil, false
        end

        local Snapshot = ActiveQuestSnapshot
        if type(Snapshot) == "table" and type(Snapshot.Info) == "table" then
            local MobName, Count = QuestData.ParseTask(Snapshot.Info.Task)
            local Progress = nil

            if type(Snapshot.Progress) == "table" and MobName then
                local Value = Snapshot.Progress[MobName]
                Progress = Value == true and Count or tonumber(Value)
            end

            -- Use the visible quest counter if the event payload omits progress.
            if Progress == nil and QuestFrame and MobName then
                for _, Descendant in ipairs(QuestFrame:GetDescendants()) do
                    if Descendant:IsA("TextLabel")
                        and string.find(string.lower(Descendant.Text), string.lower(MobName), 1, true) then
                        local Current = Descendant.Text:match("%((%d+)%s*/%s*%d+%)")
                        if Current then
                            Progress = tonumber(Current)
                            break
                        end
                    end
                end
            end

            return {
                Quest = Snapshot.InternalQuestName,
                Mob = MobName,
                Count = Count,
                Progress = Progress,
                Required = Count,
            }, true
        end

        if not QuestFrame or not QuestFrame.Visible then
            return nil, false
        end

        for _, Descendant in ipairs(QuestFrame:GetDescendants()) do
            if Descendant:IsA("TextLabel") and Descendant.Text ~= "" then
                local Text = string.lower(Descendant.Text)

                for _, Entry in ipairs(QuestData.GetEntries()) do
                    if string.find(Text, string.lower(Entry.Mob), 1, true) then
                        local Current, Required = Text:match("%((%d+)%s*/%s*(%d+)%)")
                        return {
                            Quest = Entry.Quest,
                            Mob = Entry.Mob,
                            Count = Entry.Count,
                            Progress = tonumber(Current),
                            Required = tonumber(Required) or Entry.Count,
                        }, true
                    end
                end
            end
        end

        return { Unknown = true }, true
    end

    local PendingQuestKey = nil
    local PendingQuestAt = 0
    local NextQuestAttemptAt = 0
    local LastQuestRefreshAt = 0

    local function AcceptQuest(Target)
        SetFarmAttack(false)

        local Destination = QuestData.GetQuestDestination(Target)
        if not Destination then
            SetStatus("WAITING FOR QUEST GIVER DATA")
            return false
        end

        local Root = Movement.GetRoot()
        if not Root then
            SetStatus("WAITING FOR CHARACTER")
            return false
        end

        if (Root.Position - Destination.Position).Magnitude > 12 then
            SetStatus("MOVING TO QUEST GIVER")
            Movement.MoveTo(Destination, 225)
        end

        if not Config.AutoFarmEnabled or State.Generation ~= Generation then
            return false
        end

        Root = Movement.GetRoot()
        if not Root or (Root.Position - Destination.Position).Magnitude > 24 then
            SetStatus("QUEST GIVER OUT OF REACH", true)
            return false
        end

        if os.clock() < NextQuestAttemptAt then
            return false
        end
        NextQuestAttemptAt = os.clock() + 1.5

        local Success, Result = pcall(function()
            return CommF:InvokeServer("StartQuest", Target.Quest, Target.Slot)
        end)

        if not Success then
            SetStatus("QUEST REQUEST FAILED", true)
            warn("[BF Control] StartQuest failed: " .. tostring(Result))
            return false
        end

        if Result == 0 then
            PendingQuestKey = Target.Quest .. ":" .. tostring(Target.Slot)
            PendingQuestAt = os.clock()
            SetStatus("QUEST ACCEPTED")
            return true
        end

        SetStatus("QUEST REJECTED: " .. tostring(Result), true)
        return false
    end

    local function AbandonCurrentQuest()
        SetFarmAttack(false)
        Movement.Stop()
        PendingQuestKey = nil
        ActiveAnchor = nil
        ActiveHoverY = nil

        pcall(function()
            CommF:InvokeServer("AbandonQuest")
        end)

        task.wait(0.35)
    end

    local function RunFarmStep()
        local Level = GetLevel()
        if not Level then
            Movement.Stop()
            ActiveAnchor = nil
            ActiveHoverY = nil
            SetStatus("WAITING FOR LEVEL DATA")
            SetQuestLabel(nil)
            SetFarmAttack(false)
            return
        end

        if os.clock() - LastQuestRefreshAt >= 5 then
            LastQuestRefreshAt = os.clock()
            QuestData.Refresh()
        end

        local PlayerRoot = Movement.GetRoot()
        local ExcludedBosses = {}
        for MobName, ExpireAt in pairs(UnavailableBosses) do
            if ExpireAt > os.clock() then
                ExcludedBosses[MobName] = true
            else
                UnavailableBosses[MobName] = nil
            end
        end

        local Target = QuestData.GetBestQuest(
            Level,
            PlayerRoot and PlayerRoot.Position,
            ExcludedBosses
        )
        if not Target then
            ActiveAnchor = nil
            ActiveHoverY = nil
            Movement.Stop()
            SetStatus(QuestData.GetError() or "NO LEVEL QUEST DATA", true)
            SetQuestLabel(nil)
            SetFarmAttack(false)
            return
        end

        SetQuestLabel(Target)

        local ActiveQuest, HasActiveQuest = ReadActiveQuest()
        if HasActiveQuest then
            PendingQuestKey = nil

            if ActiveQuest.Unknown then
                Movement.Stop()
                ActiveAnchor = nil
                ActiveHoverY = nil
                SetFarmAttack(false)
                SetStatus("ACTIVE QUEST NOT RECOGNIZED", true)
                return
            end

            local MatchesTarget = ActiveQuest.Quest == Target.Quest
                and ActiveQuest.Mob == Target.Mob

            if not MatchesTarget then
                ActiveAnchor = nil
                ActiveHoverY = nil
                SetStatus("SWITCHING TO LEVEL QUEST")
                AbandonCurrentQuest()
                return
            end
        else
            local TargetKey = Target.Quest .. ":" .. tostring(Target.Slot)
            if PendingQuestKey == TargetKey and os.clock() - PendingQuestAt < 3 then
                SetFarmAttack(false)
                SetStatus("WAITING FOR QUEST UPDATE")
                return
            end

            PendingQuestKey = nil
            if Target.IsBoss then
                if not PlayerRoot then
                    SetFarmAttack(false)
                    SetStatus("WAITING FOR CHARACTER")
                    return
                end

                local SpawnedBoss = EnemyUtils.FindNearest(Target.Mob, PlayerRoot.Position)
                if not SpawnedBoss then
                    local SpawnCFrame = EnemyUtils.GetSpawnCFrame(Target.Mob)
                    if not SpawnCFrame then
                        UnavailableBosses[Target.Mob] = os.clock() + 45
                        BossProbe = nil
                        SetStatus("BOSS SPAWN DATA UNAVAILABLE - SWITCHING QUEST", true)
                        return
                    end

                    if not BossProbe or BossProbe.Mob ~= Target.Mob then
                        BossProbe = { Mob = Target.Mob }
                    end

                    if not BossProbe.ReachedAt then
                        SetFarmAttack(false)
                        ActiveAnchor = nil
                        ActiveHoverY = nil
                        SetStatus("CHECKING BOSS SPAWN")
                        local Moved = Movement.MoveTo(
                            SpawnCFrame * CFrame.new(0, 16, 0),
                            225
                        )
                        if not Moved then
                            if Config.AutoFarmEnabled and State.Generation == Generation then
                                SetStatus("BOSS SPAWN CHECK FAILED", true)
                            end
                            return
                        end
                        BossProbe.ReachedAt = os.clock()
                        return
                    end

                    if os.clock() - BossProbe.ReachedAt < 3 then
                        SetFarmAttack(false)
                        SetStatus("WAITING FOR BOSS SPAWN")
                        return
                    end

                    UnavailableBosses[Target.Mob] = os.clock() + 45
                    BossProbe = nil
                    SetStatus("BOSS NOT SPAWNED - SWITCHING QUEST")
                    return
                end
                BossProbe = nil
            else
                BossProbe = nil
            end

            AcceptQuest(Target)
            return
        end

        if ActiveQuest and ActiveQuest.Progress and ActiveQuest.Required
            and ActiveQuest.Progress >= ActiveQuest.Required then
            SetFarmAttack(false)
            SetStatus("QUEST COMPLETED")
            Movement.Stop()
            return
        end

        local Root = Movement.GetRoot()
        if not Root then
            ActiveAnchor = nil
            ActiveHoverY = nil
            SetFarmAttack(false)
            SetStatus("WAITING FOR CHARACTER")
            return
        end

        local AnchorHumanoid = ActiveAnchor and EnemyUtils.GetHumanoid(ActiveAnchor)
        local AnchorRoot = ActiveAnchor and EnemyUtils.GetRoot(ActiveAnchor)

        if not ActiveAnchor
            or not ActiveAnchor.Parent
            or not AnchorHumanoid
            or AnchorHumanoid.Health <= 0
            or not AnchorRoot
            or ActiveAnchor.Name ~= Target.Mob then
            ActiveAnchor = nil
            ActiveHoverY = nil
        end

        if not ActiveAnchor then
            local NearestMob = EnemyUtils.FindNearest(Target.Mob, Root.Position)
            ActiveAnchor = NearestMob
        end

        local Mob = ActiveAnchor
        local MobRoot = Mob and EnemyUtils.GetRoot(Mob)

        if not Mob or not MobRoot then
            SetFarmAttack(false)
            ActiveAnchor = nil
            ActiveHoverY = nil
            Movement.Stop()

            local SpawnCFrame = EnemyUtils.GetSpawnCFrame(Target.Mob)
            if SpawnCFrame then
                SetStatus("MOVING TO MOB SPAWN")
                Movement.MoveTo(SpawnCFrame * CFrame.new(0, 20, 0), 225)
            else
                SetStatus("WAITING FOR MOB SPAWN")
            end

            return
        end

        -- Keep a fixed altitude for this anchor; follow horizontal movement only.
        if ActiveHoverY == nil then
            ActiveHoverY = MobRoot.Position.Y + 22
        end

        local HoverCFrame = CFrame.new(
            MobRoot.Position.X,
            ActiveHoverY,
            MobRoot.Position.Z
        )
        local HoverDistance = (Root.Position - HoverCFrame.Position).Magnitude

        if HoverDistance > 12 then
            SetFarmAttack(false)
            SetStatus("MOVING ABOVE " .. string.upper(Target.Mob))
            Movement.MoveTo(HoverCFrame, 225)
            return
        end

        Movement.HoldPosition(HoverCFrame)
        SetFarmAttack(true, Target.Mob)

        if Config.AutoFarmBringEnabled then
            Bring.Bring(Target.Mob, Mob, 350, 12)
        end

        SetStatus("FARMING " .. string.upper(Target.Mob))
    end

    task.spawn(function()
        while State.Generation == Generation and UI.ScreenGui.Parent do
            if not Config.AutoFarmEnabled then
                SetFarmAttack(false)
                task.wait(0.2)
                continue
            end

            local Success, ErrorMessage = pcall(RunFarmStep)
            if not Success then
                Movement.Stop()
                ActiveAnchor = nil
                ActiveHoverY = nil
                SetFarmAttack(false)
                SetStatus("FARM ERROR", true)
                warn("[BF Control] Auto Farm Level error: " .. tostring(ErrorMessage))
                task.wait(0.75)
            else
                task.wait(0.2)
            end
        end

        Movement.Stop()
        ActiveAnchor = nil
        ActiveHoverY = nil
        SetFarmAttack(false)
        EndFarmFastAttack()
    end)
end
