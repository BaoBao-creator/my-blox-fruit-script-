-- Blox Fruits | Auto Farm Level
-- Quest-driven farm controller. Boss tiers are intentionally skipped.

return function(Context)
    local Config = Context.Config
    local State = Context.State
    local Settings = assert(Context.Settings, "AutoFarm requires Settings.")
    local Generation = Context.Generation
    local LocalPlayer = Context.LocalPlayer
    local ReplicatedStorage = Context.ReplicatedStorage
    local CommF = Context.CommF

    local Window = assert(Context.Window, "AutoFarm requires the shared Window.")
    local SpawnTracked = assert(Context.SpawnTracked, "AutoFarm requires tracked task spawning.")
    local FarmTab = Window:CreateTab({ Name = "Farm" })
    local FarmSection = FarmTab:CreateSection({ Name = "Farm" })
    local FarmModeDropdown = FarmSection:Dropdown({
        Name = "Farm Mode",
        Options = { "Level" },
        Default = "Level",
    })
    local AutoFarmToggle = nil

    local Movement = Context.Movement
    local WeaponUtils = Context.WeaponUtils
    local EnemyUtils = Context.EnemyUtils
    local Bring = Context.Bring
    local QuestData = Context.QuestData
    local DefaultPriorityTargets = assert(Context.PriorityTargets, "AutoFarm requires PriorityTargets.")
    local ActiveFarmTargetName = nil
    local ActivePriorityController = nil
    local ActivePriorityTargetName = nil
    local ActiveBringController = nil
    local ActiveBringPosition = nil
    local ActiveFastAttackEnabled = false
    local ActiveFarmAttackRequested = false
    local SeaUnlock = Context.SeaUnlock
    local FARM_ANCHOR_CLUSTER_RADIUS = 200
    local FARM_STEP_INTERVAL = 0.1
    local FARM_HOVER_OFFSET = 22
    local FARM_HOVER_DESCENT_SPEED = 48
    local FARM_QUEST_RETRY_INTERVAL = 0.5
    local FARM_TOOL_RETRY_INTERVAL = 0.5

    local function GetWorldPosition(Value)
        local ValueType = typeof(Value)

        if ValueType == "Vector3" then
            return Value
        elseif ValueType == "CFrame" then
            return Value.Position
        elseif ValueType == "Instance" then
            if Value:IsA("BasePart") then
                return Value.Position
            elseif Value:IsA("Attachment") then
                return Value.WorldPosition
            elseif Value:IsA("Model") then
                local Success, Pivot = pcall(function()
                    return Value:GetPivot()
                end)
                return Success and Pivot.Position or nil
            end
        end

        return nil
    end

    local ResumeAfterSea2 = State.ResumeAutoFarmAfterSea2 == true
        and Movement.GetSeaId
        and Movement.GetSeaId() == 2
    Config.AutoFarmEnabled = ResumeAfterSea2 == true
    if ResumeAfterSea2 then
        Movement.Stop()
    end
    if ResumeAfterSea2 then
        State.ResumeAutoFarmAfterSea2 = nil
    end
    local function SetStatus(Text, IsError)
        State.AutoFarmStatus = tostring(Text)
        State.AutoFarmStatusIsError = IsError == true
    end

    local function SetQuestLabel(Target)
        State.AutoFarmQuest = Target
    end

    local function RefreshFarmToggle()
        if AutoFarmToggle then
            AutoFarmToggle:SetValue(Config.AutoFarmEnabled == true)
        end
    end

    local ActiveAnchor = nil
    local ActiveHoverY = nil
    local LastHoverAltitudeUpdateAt = os.clock()
    local ActiveFarmQuestKey = nil
    local PendingQuestKey = nil
    local PendingQuestAt = 0
    local NextQuestAttemptAt = 0
    local LastQuestRefreshAt = 0
    local CachedQuestLevel = nil
    local CachedQuestTarget = nil
    local NextQuestSelectionAt = 0
    local ActiveQuestSnapshot = nil
    local SeaUnlockWasActive = false

    local function SetHoverAltitude(Height)
        if type(Height) == "number" then
            ActiveHoverY = Height
            LastHoverAltitudeUpdateAt = os.clock()
        end
    end

    local function UpdateHoverAltitude(MinimumHeight)
        local Now = os.clock()
        local Elapsed = math.clamp(Now - LastHoverAltitudeUpdateAt, 0, 0.25)
        LastHoverAltitudeUpdateAt = Now

        if ActiveHoverY == nil or MinimumHeight > ActiveHoverY then
            ActiveHoverY = MinimumHeight
        else
            -- Descend toward lower targets gradually; never snap down to the ground.
            ActiveHoverY = math.max(
                MinimumHeight,
                ActiveHoverY - FARM_HOVER_DESCENT_SPEED * Elapsed
            )
        end

        return ActiveHoverY
    end

    local function HoldCurrentHover()
        local Root = Movement.GetRoot()
        if not Root then
            return false
        end

        if ActiveHoverY == nil then
            SetHoverAltitude(Root.Position.Y)
        end

        return Movement.MoveTo(Vector3.new(
            Root.Position.X,
            ActiveHoverY,
            Root.Position.Z
        ), true)
    end

    local function SetFarmBringPosition(Position)
        local Controller = Bring
        if type(Controller) ~= "table" or type(Controller.SetBringPosition) ~= "function" then return end
        if Position ~= nil and typeof(Position) ~= "Vector3" then return end

        if Position == nil then
            if ActiveBringPosition == nil then return end
            if Controller:SetBringPosition(nil) then ActiveBringPosition = nil end
            return
        end

        -- Ignore small movement jitter so Lock Mob is not repeatedly released.
        if ActiveBringPosition and (ActiveBringPosition - Position).Magnitude < 1 then return end
        if Controller:SetBringPosition(Position) then ActiveBringPosition = Position end
    end

    local function SetFarmTargetName(MobName)
        local TargetName = type(MobName) == "string" and MobName ~= "" and MobName or nil
        local Controller = Context.FastAttack
        local BringController = Bring

        if ActiveBringController ~= BringController then
            if ActiveBringController then
                if type(ActiveBringController.ClearMobNames) == "function" then
                    ActiveBringController:ClearMobNames()
                end
                if type(ActiveBringController.SetBringPosition) == "function" then
                    ActiveBringController:SetBringPosition(nil)
                end
            end
            ActiveBringController = BringController
            ActiveFarmTargetName = nil
            ActiveBringPosition = nil
        end

        if ActiveFarmTargetName ~= TargetName then
            if ActiveFarmTargetName ~= nil and TargetName ~= ActiveFarmTargetName then
                SetFarmBringPosition(nil)
            end
            if ActiveBringController then
                if ActiveFarmTargetName and type(ActiveBringController.RemoveMobName) == "function" then
                    ActiveBringController:RemoveMobName(ActiveFarmTargetName)
                end
                if TargetName and type(ActiveBringController.AddMobName) == "function" then
                    ActiveBringController:AddMobName(TargetName)
                end
            end
            ActiveFarmTargetName = TargetName
        end

        if ActivePriorityController == Controller and ActivePriorityTargetName == TargetName then
            return
        end
        if type(Controller) == "table" and type(Controller.SetPriorityTargets) == "function" then
            Controller:SetPriorityTargets(TargetName and { TargetName } or DefaultPriorityTargets)
            ActivePriorityController = Controller
            ActivePriorityTargetName = TargetName
        else
            ActivePriorityController = nil
            ActivePriorityTargetName = nil
        end
    end

    local function SetFarmAttack(Enabled, MobName)
        if MobName ~= nil then
            SetFarmTargetName(MobName)
        end

        ActiveFarmAttackRequested = Enabled == true
        local ShouldEnable = ActiveFarmAttackRequested and Settings.Values.FastAttackEnabled == true
        if ActiveFastAttackEnabled == ShouldEnable then
            return
        end

        local Controller = Context.FastAttack
        if type(Controller) == "table" and type(Controller.SetEnabled) == "function" then
            if Controller:SetEnabled(ShouldEnable) then
                ActiveFastAttackEnabled = ShouldEnable
            end
        end
    end

    -- SettingsUI calls this after changing the saved Fast Attack preference.
    State.RefreshFarmFastAttack = function()
        SetFarmAttack(ActiveFarmAttackRequested)
    end

    local function StopFarmMotion(ReleaseMovement)
        if ReleaseMovement then
            Movement.Release()
        else
            Movement.Stop()
        end
        ActiveAnchor = nil
        ActiveHoverY = nil
        LastHoverAltitudeUpdateAt = os.clock()
        SetFarmTargetName(nil)
    end

    local function SetAutoFarmEnabled(Enabled)
        local ShouldEnable = Enabled == true
        if Config.AutoFarmEnabled == ShouldEnable then
            RefreshFarmToggle()
            return true
        end

        Config.AutoFarmEnabled = ShouldEnable
        RefreshFarmToggle()

        if not ShouldEnable then
            SetFarmAttack(false)
            StopFarmMotion(true)
            PendingQuestKey = nil
            SetStatus("OFF")
            SetQuestLabel(nil)
        else
            -- Start in a stable hover; subsequent travel uses the same controller.
            Movement.Stop()
            SetFarmAttack(true)
            SetStatus("STARTING")
        end

        return true
    end

    -- Raid temporarily disables Auto Farm through the same public setter as the UI.
    State.SetAutoFarmEnabled = SetAutoFarmEnabled

    AutoFarmToggle = FarmSection:Toggle({
        Name = "Auto Farm",
        Default = Config.AutoFarmEnabled == true,
        Callback = SetAutoFarmEnabled,
    })

    State.StopAutoFarm = function()
        SetAutoFarmEnabled(false)
        StopFarmMotion()
    end

    RefreshFarmToggle()

    local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local QuestUpdate = Remotes and Remotes:FindFirstChild("QuestUpdate")
    if QuestUpdate and QuestUpdate:IsA("RemoteEvent") then
        local Connection = QuestUpdate.OnClientEvent:Connect(function(Data, Metadata)
            ActiveQuestSnapshot = type(Data) == "table" and Data or nil

            if type(Metadata) == "table" and Metadata.Context == "Complete" then
                ActiveQuestSnapshot = nil
                PendingQuestKey = nil
                SetFarmTargetName(nil)
                if Config.AutoFarmEnabled then
                    HoldCurrentHover()
                end
            end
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

    local function GetQuestFrame()
        local PlayerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local MainGui = PlayerGui and PlayerGui:FindFirstChild("Main")
        return MainGui and MainGui:FindFirstChild("Quest") or nil
    end

    local function ReadActiveQuest()
        local QuestFrame = GetQuestFrame()
        if QuestFrame and not QuestFrame.Visible then
            return nil, false
        end

        local Snapshot = ActiveQuestSnapshot
        if type(Snapshot) == "table" and type(Snapshot.Info) == "table" then
            local MobName, Count = QuestData.ParseTask(Snapshot.Info.Task)
            if MobName then
                local Progress = nil
                if type(Snapshot.Progress) == "table" then
                    local Value = Snapshot.Progress[MobName]
                    Progress = Value == true and Count or tonumber(Value)
                end

                if Progress == nil and QuestFrame then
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

                local Entry = QuestData.FindEntry(Snapshot.InternalQuestName, MobName)
                return {
                    Quest = Snapshot.InternalQuestName,
                    Mob = MobName,
                    Count = Count,
                    Progress = Progress,
                    Required = Count,
                    IsBoss = Count == 1 or (Entry and Entry.IsBoss == true) or false,
                }, true
            end
        end

        if QuestFrame and QuestFrame.Visible then
            for _, Descendant in ipairs(QuestFrame:GetDescendants()) do
                if Descendant:IsA("TextLabel") and Descendant.Text ~= "" then
                    local Text = string.lower(Descendant.Text)
                    for _, Entry in ipairs(QuestData.GetEntries()) do
                        if string.find(Text, string.lower(Entry.Mob), 1, true) then
                            local Current, Required = Descendant.Text:match("%((%d+)%s*/%s*(%d+)%)")
                            return {
                                Quest = Entry.Quest,
                                Mob = Entry.Mob,
                                Count = Entry.Count,
                                Progress = tonumber(Current),
                                Required = tonumber(Required) or Entry.Count,
                                IsBoss = Entry.IsBoss == true,
                            }, true
                        end
                    end
                end
            end

            return { Unknown = true }, true
        end

        return nil, false
    end

    local function AcceptQuest(Target)

        local Destination = QuestData.GetQuestDestination(Target)
        local DestinationPosition = GetWorldPosition(Destination)
        if not DestinationPosition then
            SetStatus("WAITING FOR QUEST GIVER DATA")
            return false
        end

        local Root = Movement.GetRoot()
        if not Root then
            SetStatus("WAITING FOR CHARACTER")
            return false
        end

        if (Root.Position - DestinationPosition).Magnitude > 12 then
            SetStatus("MOVING TO QUEST GIVER")
            local Moved = Movement.MoveTo(DestinationPosition, true)
            if not Moved and Config.AutoFarmEnabled then
                HoldCurrentHover()
                SetStatus("QUEST GIVER MOVEMENT FAILED", true)
                return false
            end
        end

        if not Config.AutoFarmEnabled or State.Generation ~= Generation then
            return false
        end

        Root = Movement.GetRoot()
        if not Root or (Root.Position - DestinationPosition).Magnitude > 24 then
            HoldCurrentHover()
            SetStatus("QUEST GIVER OUT OF REACH", true)
            return false
        end

        -- Hold the arrival position while StartQuest is pending.
        SetHoverAltitude(Root.Position.Y)
        Movement.MoveTo(Root.Position, true)

        if os.clock() < NextQuestAttemptAt then
            return false
        end
        NextQuestAttemptAt = os.clock() + 0.75

        local Success, Result = pcall(function()
            return CommF:InvokeServer("StartQuest", Target.Quest, Target.Slot)
        end)

        if not Success then
            SetStatus("QUEST REQUEST FAILED", true)
            warn("[BF Control] StartQuest failed: " .. tostring(Result))
            return false
        end

        if Result == 0 or Result == true or Result == nil then
            PendingQuestKey = Target.Quest .. ":" .. tostring(Target.Slot)
            PendingQuestAt = os.clock()
            SetStatus(Result == nil and "WAITING FOR QUEST UPDATE" or "QUEST ACCEPTED")
            return true
        end

        SetStatus("QUEST REJECTED", true)
        NextQuestAttemptAt = os.clock() + 3
        return false
    end

    local function AbandonCurrentQuest()
        SetFarmTargetName(nil)
        ActiveAnchor = nil
        PendingQuestKey = nil
        HoldCurrentHover()

        pcall(function()
            CommF:InvokeServer("AbandonQuest")
        end)

        task.wait(0.1)
    end

    local function FindBestAnchor(MobName, Origin)
        -- Bring retry cooldowns are private to Bring; they never remove an NPC
        -- from the hover/anchor candidate pool.
        local Candidates = EnemyUtils.GetAlive(MobName)
        if #Candidates == 0 then
            return nil
        end

        local Radius = FARM_ANCHOR_CLUSTER_RADIUS
        local RadiusSquared = Radius * Radius
        local Records = {}

        -- Resolve each NPC root/position once instead of repeating instance lookups in O(n²).
        for _, Model in ipairs(Candidates) do
            local Root = EnemyUtils.GetRoot(Model)
            if Root then
                Records[#Records + 1] = {
                    Model = Model,
                    Position = Root.Position,
                }
            end
        end

        local BestModel
        local BestScore = -math.huge

        for _, Candidate in ipairs(Records) do
            local NearbyCount = 0

            for _, Other in ipairs(Records) do
                local Offset = Other.Position - Candidate.Position
                if Offset:Dot(Offset) <= RadiusSquared then
                    NearbyCount = NearbyCount + 1
                    if NearbyCount >= 10 then
                        break
                    end
                end
            end

            local Distance = Origin and (Candidate.Position - Origin).Magnitude or 0
            local Score = (NearbyCount * NearbyCount) / (Distance + 100)

            if not BestModel or Score > BestScore then
                BestModel = Candidate.Model
                BestScore = Score
            end
        end

        return BestModel
    end

    local function GetNearestSpawn(MobName, Origin)
        local SpawnCFrames = EnemyUtils.GetSpawnCFrames(MobName)
        local Best
        local BestDistance = math.huge

        for _, SpawnValue in ipairs(SpawnCFrames) do
            local SpawnPosition = GetWorldPosition(SpawnValue)
            if SpawnPosition then
                local Distance = Origin
                    and (SpawnPosition - Origin).Magnitude
                    or 0

                if not Best or Distance < BestDistance then
                    Best = SpawnPosition
                    BestDistance = Distance
                end
            end
        end

        return Best
    end

    local CachedFarmTool = nil
    local CachedFarmToolCategory = nil
    local CachedFarmToolCharacter = nil
    local NextFarmToolAttemptAt = 0

    local function EquipSelectedWeapon()
        if not WeaponUtils then
            return false
        end

        local Character = LocalPlayer.Character
        local Category = Config.FarmWeapon or "Melee"

        if CachedFarmToolCategory ~= Category or CachedFarmToolCharacter ~= Character then
            CachedFarmTool = nil
            CachedFarmToolCategory = Category
            CachedFarmToolCharacter = Character
            NextFarmToolAttemptAt = 0
        end

        if CachedFarmTool and CachedFarmTool.Parent == Character then
            return true
        end

        local Now = os.clock()
        if Now < NextFarmToolAttemptAt then
            return false
        end

        NextFarmToolAttemptAt = Now + FARM_TOOL_RETRY_INTERVAL
        local Tool = WeaponUtils.Equip(Category)
        if Tool and Tool.Parent == Character then
            CachedFarmTool = Tool
            NextFarmToolAttemptAt = 0
            return true
        end

        CachedFarmTool = nil
        return false
    end

    local function RunFarmStep()
        local Level = GetLevel()
        if not Level then
            SetFarmTargetName(nil)
            ActiveAnchor = nil
            HoldCurrentHover()
            SetStatus("WAITING FOR LEVEL DATA")
            SetQuestLabel(nil)
            return
        end

        -- At Level 700 in Sea 1, hand control to the dedicated unlock state machine.
        -- It pauses normal quest farming, but reuses FastAttack for the Ice Admiral.
        local CurrentSea = Movement.GetSeaId and Movement.GetSeaId()
        if Level >= 700 and CurrentSea == 1 and SeaUnlock then
            if not SeaUnlockWasActive then
                Movement.Stop()
                ActiveAnchor = nil
                ActiveHoverY = nil
                SeaUnlockWasActive = true
            end

            local Handled, SeaStatus, SeaAttackTarget = SeaUnlock.Step(Level)
            if Handled then
                SetFarmBringPosition(nil)
                SetFarmTargetName(SeaAttackTarget)
                SetFarmAttack(SeaAttackTarget ~= nil, SeaAttackTarget)
                SetStatus(SeaStatus or "UNLOCKING SECOND SEA")
                SetQuestLabel(nil)
                return
            end
        elseif SeaUnlockWasActive then
            Movement.Stop()
            ActiveAnchor = nil
            ActiveHoverY = nil
            SeaUnlockWasActive = false
            SetFarmTargetName(nil)
        end

        local Now = os.clock()
        if not QuestData.IsReady() and Now - LastQuestRefreshAt >= 5 then
            LastQuestRefreshAt = Now
            QuestData.Refresh()
            CachedQuestTarget = nil
            NextQuestSelectionAt = 0
        end

        local PlayerRoot = Movement.GetRoot()
        if CachedQuestLevel ~= Level then
            CachedQuestLevel = Level
            CachedQuestTarget = nil
            NextQuestSelectionAt = 0
        end

        if not CachedQuestTarget and Now >= NextQuestSelectionAt then
            CachedQuestTarget = QuestData.GetBestQuest(
                Level,
                PlayerRoot and PlayerRoot.Position
            )
            NextQuestSelectionAt = Now + FARM_QUEST_RETRY_INTERVAL
        end

        local Target = CachedQuestTarget

        if not Target then
            SetFarmTargetName(nil)
            ActiveAnchor = nil
            HoldCurrentHover()
            SetStatus(QuestData.GetError() or "NO REGULAR QUEST", true)
            SetQuestLabel(nil)
            return
        end

        SetFarmTargetName(Target.Mob)
        SetQuestLabel(Target)

        local TargetQuestKey = Target.Quest .. ":" .. tostring(Target.Slot)
        if ActiveFarmQuestKey ~= TargetQuestKey then
            ActiveFarmQuestKey = TargetQuestKey
            PendingQuestKey = nil
            PendingQuestAt = 0
            NextQuestAttemptAt = 0
            ActiveAnchor = nil
            HoldCurrentHover()
        end

        local ActiveQuest, HasActiveQuest = ReadActiveQuest()
        if HasActiveQuest then
            PendingQuestKey = nil

            local MatchesTarget = not ActiveQuest.Unknown
                and not ActiveQuest.IsBoss
                and ActiveQuest.Mob == Target.Mob
                and (not ActiveQuest.Quest or ActiveQuest.Quest == Target.Quest)

            if not MatchesTarget then
                SetStatus("SWITCHING TO REGULAR LEVEL QUEST")
                AbandonCurrentQuest()
                return
            end
        else
            local TargetKey = Target.Quest .. ":" .. tostring(Target.Slot)
            if PendingQuestKey == TargetKey and os.clock() - PendingQuestAt < 1.5 then
                SetStatus("WAITING FOR QUEST UPDATE")
                return
            end

            PendingQuestKey = nil
            AcceptQuest(Target)
            return
        end

        if ActiveQuest.Progress and ActiveQuest.Required
            and ActiveQuest.Progress >= ActiveQuest.Required then
            SetFarmTargetName(nil)

            HoldCurrentHover()

            ActiveAnchor = nil
            SetStatus("QUEST COMPLETED")
            return
        end

        local Root = Movement.GetRoot()
        if not Root then
            StopFarmMotion()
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
            ActiveAnchor = FindBestAnchor(Target.Mob, Root.Position)
        end

        local Mob = ActiveAnchor
        local MobRoot = Mob and EnemyUtils.GetRoot(Mob)

        if not Mob or not MobRoot then
            ActiveAnchor = nil
            SetFarmBringPosition(nil)

            local SpawnPosition = GetNearestSpawn(Target.Mob, Root.Position)
            if SpawnPosition then
                local SpawnHoverY = UpdateHoverAltitude(SpawnPosition.Y + FARM_HOVER_OFFSET)
                local SpawnTarget = Vector3.new(
                    SpawnPosition.X,
                    SpawnHoverY,
                    SpawnPosition.Z
                )
                local HorizontalOffset = Vector3.new(
                    Root.Position.X - SpawnTarget.X,
                    0,
                    Root.Position.Z - SpawnTarget.Z
                )

                if HorizontalOffset.Magnitude > 14 then
                    SetStatus("MOVING TO MOB SPAWN")
                    Movement.MoveTo(SpawnTarget, true)
                else
                    SetStatus("WAITING FOR MOB SPAWN")
                    Movement.MoveTo(SpawnTarget, true)
                end
            else
                if ActiveHoverY == nil then
                    SetHoverAltitude(Root.Position.Y + FARM_HOVER_OFFSET)
                end
                Movement.MoveTo(Vector3.new(Root.Position.X, ActiveHoverY, Root.Position.Z), true)
                SetStatus("WAITING FOR MOB SPAWN")
            end
            return
        end

        -- Supply an explicit destination; Bring never infers its own target.
        SetFarmBringPosition(MobRoot.Position)

        local MinimumHoverY = MobRoot.Position.Y + FARM_HOVER_OFFSET
        ActiveHoverY = UpdateHoverAltitude(MinimumHoverY)

        local HoverPosition = Vector3.new(
            MobRoot.Position.X,
            ActiveHoverY,
            MobRoot.Position.Z
        )
        local HorizontalOffset = Vector3.new(
            Root.Position.X - HoverPosition.X,
            0,
            Root.Position.Z - HoverPosition.Z
        )

        if HorizontalOffset.Magnitude > 14 then
            SetStatus("MOVING ABOVE " .. string.upper(Target.Mob))
            Movement.MoveTo(HoverPosition, true)
            return
        end

        Movement.MoveTo(HoverPosition, true)

        if not EquipSelectedWeapon() then
            SetStatus("WAITING FOR " .. string.upper(Config.FarmWeapon or "MELEE") .. " WEAPON")
            return
        end

        SetFarmAttack(true, Target.Mob)

        SetStatus("FARMING " .. string.upper(Target.Mob))
    end

    SpawnTracked(function()
        while State.Generation == Generation and not State.IsShuttingDown
            and not Window:IsDestroyed() do
            -- Movement owns Tween, AntiGravity and hover; Auto Farm only sends movement requests.

            if not Config.AutoFarmEnabled then
                task.wait(0.2)
                continue
            end

            local Success, ErrorMessage = xpcall(RunFarmStep, function(Error)
                if debug and type(debug.traceback) == "function" then
                    return debug.traceback(tostring(Error), 2)
                end
                return tostring(Error)
            end)

            if not Success then
                -- Keep Fast Attack enabled for this Auto Farm session; it idles
                -- naturally when no valid target is available during recovery.
                pcall(HoldCurrentHover)
                SetStatus("FARM ERROR", true)
                warn("[BF Control] Auto Farm error:\n" .. tostring(ErrorMessage))
                task.wait(0.75)
            else
                task.wait(FARM_STEP_INTERVAL)
            end
        end

        StopFarmMotion(true)
    end)
end
