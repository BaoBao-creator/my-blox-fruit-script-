-- Blox Fruits | Raid Automation
-- Buys/equips Special Microchips, starts raids, tracks Raid islands and
-- routes only Raid-region NPCs through the existing server-validated FastAttack pipeline.

return function(Context)
    local State = Context.State
    local Generation = Context.Generation
    local LocalPlayer = Context.LocalPlayer
    local ReplicatedStorage = Context.ReplicatedStorage
    local Workspace = Context.Workspace or workspace
    local CommF = Context.CommF
    local Movement = Context.Movement
    local EnemyUtils = Context.EnemyUtils
    local WeaponUtils = Context.WeaponUtils
    local Page = Context.UI.RaidPage

    local UI = Context.UI
    local Create = UI.Create
    local AddCorner = UI.AddCorner
    local AddStroke = UI.AddStroke
    local Colors = UI.Colors

    local Enemies = Context.Enemies or Workspace:FindFirstChild("Enemies")
    local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local RaidRemote = Remotes and Remotes:FindFirstChild("Raids")

    local RAID_ISLAND_RADIUS = 1050
    local RAID_MARKER_MAX_DISTANCE = 4200
    local RAID_APPROACH_DISTANCE = 62
    local RAID_WORK_INTERVAL = 0.35
    local CHIP_RETRY_INTERVAL = 30
    local SUMMON_RETRY_INTERVAL = 14
    local FINISH_SETTLE_TIME = 5

    local RaidConfig = {}
    local RaidConfigError = nil
    do
        local Module = ReplicatedStorage:FindFirstChild("Raids")
        if Module then
            local Ok, Result = pcall(require, Module)
            if Ok and type(Result) == "table" then
                RaidConfig = Result
            else
                RaidConfigError = tostring(Result)
            end
        else
            RaidConfigError = "ReplicatedStorage.Raids is missing."
        end
    end

    local NormalRaids = type(RaidConfig.raids) == "table" and RaidConfig.raids or {
        "Flame", "Ice", "Quake", "Light", "Dark", "Spider", "Magma", "Buddha", "Sand"
    }
    local AdvancedRaids = type(RaidConfig.advancedRaids) == "table" and RaidConfig.advancedRaids or {
        "Phoenix", "Dough"
    }

    local SelectedRaid = NormalRaids[1] or "Flame"
    local ChipAlreadyPresent = false
    local AdvancedUnlocks = nil
    local ChipPurchaseBusy = false
    local SummonBusy = false
    local AutoRaidEnabled = false
    local AutoRaidToken = 0
    local NextChipAttemptAt = 0
    local NextSummonAttemptAt = 0
    local RaidEventState = nil
    local RaidEventAt = 0
    local RaidFinishedUntil = 0
    local CurrentRaidIsland = nil
    local CurrentRaidMobCount = 0
    local CurrentRaidNearestMob = nil
    local MoveInProgress = false
    local AutoFarmWasEnabled = false
    local RestoredAutoFarm = false
    local LastStatus = ""
    local LastStatusAt = 0
    local RaidTypeButton = nil
    local ChoicePanel = nil
    local AutoRaidButton = nil
    local StatusLabel = nil
    local RefreshAutoButton = nil

    local function SetStatus(Message, IsError)
        Message = tostring(Message)
        if StatusLabel and StatusLabel.Parent then
            StatusLabel.Text = Message
            StatusLabel.TextColor3 = IsError
                and Color3.fromRGB(225, 135, 135)
                or Colors.Text
        end
        if Message ~= LastStatus or os.clock() - LastStatusAt > 8 then
            LastStatus = Message
            LastStatusAt = os.clock()
        end
    end

    local function IsAdvancedRaid(Name)
        for _, Value in ipairs(AdvancedRaids) do
            if Value == Name then
                return true
            end
        end
        return false
    end

    local function IsAdvancedUnlocked(Name)
        if not IsAdvancedRaid(Name) then
            return true
        end
        return type(AdvancedUnlocks) == "table"
            and (AdvancedUnlocks[Name] == true or AdvancedUnlocks[Name] == 1)
    end

    local function UpdateRaidTypeButton()
        if ChipAlreadyPresent then
            RaidTypeButton.Text = "Raid Type: chip already held"
            RaidTypeButton.AutoButtonColor = false
        else
            RaidTypeButton.Text = "Raid Type: " .. tostring(SelectedRaid) .. "  v"
            RaidTypeButton.AutoButtonColor = true
        end
    end

    local function SetSelectedRaid(Name)
        if type(Name) ~= "string" or Name == "" then
            return
        end
        if ChipAlreadyPresent then
            SetStatus("A Special Microchip is already held. Its Raid type was set when it was purchased; use it before selecting another.", true)
            ChoicePanel.Visible = false
            return
        end

        SelectedRaid = Name
        UpdateRaidTypeButton()
        ChoicePanel.Visible = false
        if IsAdvancedRaid(Name) and AdvancedUnlocks and not IsAdvancedUnlocked(Name) then
            SetStatus(Name .. " Raid is locked. Complete its unlock requirements first.", true)
        else
            SetStatus("Selected " .. Name .. " Raid.")
        end
    end

    local function GetPlayerGui()
        return LocalPlayer:FindFirstChildOfClass("PlayerGui")
    end

    local function GetRaidTimer()
        local PlayerGui = GetPlayerGui()
        local MainGui = PlayerGui and PlayerGui:FindFirstChild("Main")
        return MainGui and MainGui:FindFirstChild("Timer") or nil
    end

    local function IsTimerVisible()
        local Timer = GetRaidTimer()
        return Timer ~= nil and Timer.Visible == true
    end

    local function IsRaidActive()
        if RaidEventState == true then
            return true
        end

        if RaidEventState == false and os.clock() - RaidEventAt <= FINISH_SETTLE_TIME then
            return false
        end

        return IsTimerVisible()
    end

    local function GetSeaId()
        return Movement and type(Movement.GetSeaId) == "function"
            and Movement.GetSeaId()
            or nil
    end

    local function GetChipTool()
        local Character = LocalPlayer.Character
        local Backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
            or LocalPlayer:FindFirstChild("Backpack")

        for _, Container in ipairs({ Character, Backpack }) do
            if Container then
                for _, Tool in ipairs(Container:GetChildren()) do
                    if Tool:IsA("Tool") then
                        local OriginalName = tostring(Tool:GetAttribute("OriginalName") or "")
                        local LowerName = string.lower(Tool.Name)
                        if LowerName == "special microchip"
                            or string.find(LowerName, "microchip", 1, true)
                            or string.find(string.lower(OriginalName), "microchip", 1, true) then
                            return Tool
                        end
                    end
                end
            end
        end

        return nil
    end

    ChipAlreadyPresent = GetChipTool() ~= nil

    local function EquipChip()
        local Tool = GetChipTool()
        local Character = LocalPlayer.Character
        local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
        if not Tool or not Character or not Humanoid then
            return false, "Special Microchip not found or character unavailable."
        end

        if Tool.Parent ~= Character then
            local Ok, ErrorMessage = pcall(function()
                Humanoid:EquipTool(Tool)
            end)
            if not Ok then
                return false, tostring(ErrorMessage)
            end
        end

        return Tool.Parent == Character, Tool
    end

    local function CheckRaidNpc()
        if not CommF then
            return false, "CommF_ is unavailable."
        end

        local Ok, CanEnter, Unlocks = pcall(function()
            return CommF:InvokeServer("RaidsNpc", "Check")
        end)
        if not Ok then
            return false, "Raid NPC check failed: " .. tostring(CanEnter)
        end
        if CanEnter == 0 or CanEnter == false or CanEnter == nil then
            return false, "Raid access unavailable. Level 1100 is required."
        end

        AdvancedUnlocks = type(Unlocks) == "table" and Unlocks or {}
        return true, AdvancedUnlocks
    end

    local function PurchaseSelectedChip()
        if ChipPurchaseBusy then
            return false, "Chip purchase request is already running."
        end
        if GetChipTool() then
            ChipAlreadyPresent = true
            UpdateRaidTypeButton()
            return true, "Special Microchip already in Backpack/Character."
        end
        if os.clock() < NextChipAttemptAt then
            return false, "Chip purchase cooldown: " .. tostring(math.ceil(NextChipAttemptAt - os.clock())) .. "s."
        end

        ChipPurchaseBusy = true
        NextChipAttemptAt = os.clock() + CHIP_RETRY_INTERVAL

        local CheckOk, CheckResult = CheckRaidNpc()
        if not CheckOk then
            NextChipAttemptAt = os.clock() + 60
            ChipPurchaseBusy = false
            return false, CheckResult
        end

        if IsAdvancedRaid(SelectedRaid) and not IsAdvancedUnlocked(SelectedRaid) then
            NextChipAttemptAt = os.clock() + 120
            ChipPurchaseBusy = false
            return false, SelectedRaid .. " Raid is locked for this account."
        end

        local Ok, Result = pcall(function()
            return CommF:InvokeServer("RaidsNpc", "Select", SelectedRaid)
        end)
        ChipPurchaseBusy = false

        if not Ok then
            NextChipAttemptAt = os.clock() + 60
            return false, "Chip request failed: " .. tostring(Result)
        end
        if Result == 1 or Result == true then
            return true, "Chip purchase accepted for " .. SelectedRaid .. ". Waiting for Tool..."
        end
        if Result == 0 then
            NextChipAttemptAt = os.clock() + 600
            return false, "You must be Level 1100 to buy a Raid Microchip."
        end
        if type(Result) == "string" then
            -- The Scientist says the normal chip purchase is limited to once every
            -- two hours. Respect explicit server cooldown text instead of retrying it.
            local LowerResult = string.lower(Result)
            local IsTwoHourCooldown = string.find(LowerResult, "2 hour", 1, true) ~= nil
                or string.find(LowerResult, "every 2", 1, true) ~= nil
                or string.find(LowerResult, "cooldown", 1, true) ~= nil

            NextChipAttemptAt = os.clock() + (IsTwoHourCooldown and 2 * 60 * 60 or 120)
            return false, Result
        end
        NextChipAttemptAt = os.clock() + 60
        return false, "Chip request returned: " .. tostring(Result)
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
            local Success, Pivot = pcall(function()
                return Value:GetPivot()
            end)
            if Success then
                return Pivot.Position
            end

            local Part = Value:FindFirstChildWhichIsA("BasePart", true)
            return Part and Part.Position or nil
        end

        local Part = Value:FindFirstChildWhichIsA("BasePart", true)
        return Part and Part.Position or nil
    end

    local function GetRaidIslandMarkers()
        local WorldOrigin = Workspace:FindFirstChild("_WorldOrigin")
        local Locations = WorldOrigin and WorldOrigin:FindFirstChild("Locations")
        local Root = Movement and Movement.GetRoot and Movement.GetRoot()
        local Result = {}

        if not Locations or not Root then
            return Result
        end

        for _, Marker in ipairs(Locations:GetChildren()) do
            local Index = tonumber(Marker.Name:match("^Island (%d+)$"))
            if Index then
                local Position = GetWorldPosition(Marker)
                if Position then
                    local Distance = (Position - Root.Position).Magnitude
                    if Distance <= RAID_MARKER_MAX_DISTANCE then
                        Result[#Result + 1] = {
                            Instance = Marker,
                            Name = Marker.Name,
                            Index = Index,
                            Position = Position,
                            Distance = Distance,
                            Count = 0,
                            NearestMob = nil,
                            NearestMobDistance = math.huge,
                        }
                    end
                end
            end
        end

        table.sort(Result, function(A, B)
            return A.Index < B.Index
        end)
        return Result
    end

    local function GetEnemyParts(Model)
        local Humanoid = EnemyUtils and EnemyUtils.GetHumanoid and EnemyUtils.GetHumanoid(Model)
            or Model:FindFirstChildOfClass("Humanoid")
        local Root = EnemyUtils and EnemyUtils.GetRoot and EnemyUtils.GetRoot(Model)
            or Model:FindFirstChild("HumanoidRootPart")
            or Model.PrimaryPart

        if not Humanoid or Humanoid.Health <= 0 or not Root then
            return nil, nil
        end

        return Humanoid, Root
    end

    local function RefreshRaidIsland()
        CurrentRaidIsland = nil
        CurrentRaidMobCount = 0
        CurrentRaidNearestMob = nil

        if not Enemies then
            Enemies = Workspace:FindFirstChild("Enemies")
        end

        local Root = Movement and Movement.GetRoot and Movement.GetRoot()
        local Markers = GetRaidIslandMarkers()
        if not Root or #Markers == 0 then
            return nil, 0, nil
        end

        local Alive = {}
        for _, Model in ipairs(Enemies and Enemies:GetChildren() or {}) do
            local Humanoid, EnemyRoot = GetEnemyParts(Model)
            if Humanoid and EnemyRoot then
                table.insert(Alive, {
                    Model = Model,
                    Root = EnemyRoot,
                    Distance = (EnemyRoot.Position - Root.Position).Magnitude,
                })
            end
        end

        for _, Enemy in ipairs(Alive) do
            local BestMarker
            local BestDistance = math.huge
            for _, Marker in ipairs(Markers) do
                local Distance = (Enemy.Root.Position - Marker.Position).Magnitude
                if Distance < BestDistance then
                    BestMarker = Marker
                    BestDistance = Distance
                end
            end

            if BestMarker and BestDistance <= RAID_ISLAND_RADIUS then
                BestMarker.Count = BestMarker.Count + 1
                if Enemy.Distance < BestMarker.NearestMobDistance then
                    BestMarker.NearestMobDistance = Enemy.Distance
                    BestMarker.NearestMob = Enemy.Model
                end
            end
        end

        local BestTarget
        for _, Marker in ipairs(Markers) do
            if Marker.Count > 0 and (not BestTarget
                or Marker.Distance < BestTarget.Distance
                or (Marker.Distance == BestTarget.Distance and Marker.Count > BestTarget.Count)) then
                BestTarget = Marker
            end
        end

        if not BestTarget then
            -- No living Raid wave is visible. Keep the nearest marker for status only;
            -- do not broaden target selection to ordinary world NPCs.
            BestTarget = Markers[1]
            for _, Marker in ipairs(Markers) do
                if Marker.Distance < BestTarget.Distance then
                    BestTarget = Marker
                end
            end
        end

        CurrentRaidIsland = BestTarget
        CurrentRaidMobCount = BestTarget and BestTarget.Count or 0
        CurrentRaidNearestMob = BestTarget and BestTarget.NearestMob or nil
        return CurrentRaidIsland, CurrentRaidMobCount, CurrentRaidNearestMob
    end

    local function IsRaidTarget(Model)
        if not AutoRaidEnabled or not IsRaidActive() or not CurrentRaidIsland
            or CurrentRaidMobCount <= 0 then
            return false
        end
        if not Enemies or Model.Parent ~= Enemies then
            return false
        end

        local Humanoid, Root = GetEnemyParts(Model)
        if not Humanoid or not Root then
            return false
        end

        local Distance = (Root.Position - CurrentRaidIsland.Position).Magnitude
        if Distance > RAID_ISLAND_RADIUS then
            return false
        end

        -- If Raid markers overlap, a model belongs to the closest marker only.
        local ClosestMarker
        local ClosestDistance = math.huge
        for _, Marker in ipairs(GetRaidIslandMarkers()) do
            local MarkerDistance = (Root.Position - Marker.Position).Magnitude
            if MarkerDistance < ClosestDistance then
                ClosestMarker = Marker
                ClosestDistance = MarkerDistance
            end
        end

        return ClosestMarker ~= nil
            and ClosestMarker.Instance == CurrentRaidIsland.Instance
            and ClosestDistance <= RAID_ISLAND_RADIUS
    end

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
            return nil, "Raids are supported only in Sea 2 and Sea 3."
        end

        if not SummonRoot then
            return nil, "Raid summon button is not present in this Sea."
        end

        local Detector = SummonRoot:FindFirstChildWhichIsA("ClickDetector", true)
        if not Detector then
            return nil, "Raid summon ClickDetector is missing."
        end

        local Part = Detector.Parent
        if Part and not Part:IsA("BasePart") then
            Part = Detector:FindFirstAncestorWhichIsA("BasePart")
        end
        if not Part then
            return nil, "Raid summon button has no BasePart."
        end

        return Detector, Part.Position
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

    local function FireSummonClick(Detector)
        local FireClickDetector = GetExecutorFunction("fireclickdetector")
        if not FireClickDetector then
            return false, "Executor has no fireclickdetector. Click the summon button manually."
        end

        local Ok, ErrorMessage = pcall(function()
            FireClickDetector(Detector)
        end)
        if not Ok then
            return false, "Summon click failed: " .. tostring(ErrorMessage)
        end
        return true
    end

    local function StartRaidAttempt()
        if SummonBusy or IsRaidActive() then
            return
        end

        local Tool = GetChipTool()
        if not Tool then
            SetStatus("No Special Microchip. Buy the selected chip first.", true)
            return
        end

        local Detector, ButtonPosition = GetSummonClickDetector()
        if not Detector then
            NextSummonAttemptAt = os.clock() + SUMMON_RETRY_INTERVAL
            SetStatus(ButtonPosition, true)
            return
        end

        SummonBusy = true
        task.spawn(function()
            local Ok, Result = pcall(function()
                local Equipped, EquipResult = EquipChip()
                if not Equipped then
                    error(tostring(EquipResult or "Could not equip Special Microchip."))
                end

                local Root = Movement and Movement.GetRoot and Movement.GetRoot()
                if not Root then
                    error("Character root is unavailable.")
                end

                local Distance = (ButtonPosition - Root.Position).Magnitude
                if Distance > 8 then
                    SetStatus("Moving to the Sea " .. tostring(GetSeaId()) .. " Raid summon button...")
                    local Moved, MoveError = Movement.MoveTo(
                        ButtonPosition + Vector3.new(0, 3, 0),
                        300,
                        true
                    )
                    if not Moved then
                        error("Could not reach the summon button: " .. tostring(MoveError))
                    end
                end

                if not AutoRaidEnabled or State.Generation ~= Generation then
                    return "Auto Raid was stopped before summon."
                end

                local ReEquipped, ReEquipError = EquipChip()
                if not ReEquipped then
                    error(tostring(ReEquipError or "Microchip is no longer equipped."))
                end

                local Clicked, ClickError = FireSummonClick(Detector)
                if not Clicked then
                    error(ClickError)
                end

                NextSummonAttemptAt = os.clock() + SUMMON_RETRY_INTERVAL
                return "Summon click sent. Waiting for the Raid StartTimer event..."
            end)

            SummonBusy = false
            if not AutoRaidEnabled or State.Generation ~= Generation then
                return
            end

            if Ok then
                SetStatus(tostring(Result))
            else
                NextSummonAttemptAt = os.clock() + SUMMON_RETRY_INTERVAL
                SetStatus(tostring(Result), true)
            end
        end)
    end

    local function RestoreAutoFarm()
        State.RaidAutomationEnabled = false
        if type(State.SetRaidAttackEnabled) == "function" then
            State.SetRaidAttackEnabled(false)
        else
            State.RaidAttackEnabled = false
            State.RaidTargetFilter = nil
        end

        local DidRestore = AutoFarmWasEnabled and not RestoredAutoFarm
        if DidRestore and type(State.SetAutoFarmEnabled) == "function" then
            RestoredAutoFarm = true
            State.SetAutoFarmEnabled(true)
        else
            DidRestore = false
        end
        AutoFarmWasEnabled = false
        return DidRestore
    end

    local function WaitForRaidToFinishAndRestore()
        task.spawn(function()
            while State.Generation == Generation
                and (IsRaidActive() or os.clock() < RaidFinishedUntil) do
                task.wait(0.5)
            end

            if State.Generation == Generation and State.RaidAutomationEnabled then
                local DidRestore = RestoreAutoFarm()
                SetStatus(DidRestore
                    and "Raid finished. Previous Auto Farm state restored."
                    or "Raid finished. Auto Farm is available again.")
            end
        end)
    end

    local function StopAutoRaid(Reason)
        AutoRaidEnabled = false
        AutoRaidToken = AutoRaidToken + 1
        State.RaidAutomationEnabled = IsRaidActive()

        if type(State.SetRaidAttackEnabled) == "function" then
            State.SetRaidAttackEnabled(false)
        else
            State.RaidAttackEnabled = false
            State.RaidTargetFilter = nil
        end

        if Movement and type(Movement.Stop) == "function" then
            Movement.Stop()
        end

        MoveInProgress = false

        if IsRaidActive() then
            SetStatus("Auto Raid is OFF. Auto Farm remains locked until this Raid finishes.")
            WaitForRaidToFinishAndRestore()
        else
            RestoreAutoFarm()
            SetStatus(Reason or "Auto Raid is OFF.")
        end

        RefreshAutoButton()
    end

    local function SetAutoRaid(Enabled)
        if Enabled == true and GetSeaId() ~= 2 and GetSeaId() ~= 3 then
            SetStatus("Auto Raid requires Sea 2 or Sea 3.", true)
            return
        end

        if AutoRaidEnabled == (Enabled == true) then
            RefreshAutoButton()
            return
        end

        if not Enabled then
            StopAutoRaid("Auto Raid is OFF.")
            return
        end

        AutoRaidEnabled = true
        AutoRaidToken = AutoRaidToken + 1
        local Token = AutoRaidToken
        AutoFarmWasEnabled = Context.Config.AutoFarmEnabled == true
        RestoredAutoFarm = false
        State.RaidAutomationEnabled = true

        if AutoFarmWasEnabled and type(State.SetAutoFarmEnabled) == "function" then
            State.SetAutoFarmEnabled(false)
        end

        RefreshAutoButton()
        SetStatus("Auto Raid is ON. Checking Raid state and Special Microchip...")

        task.spawn(function()
            while AutoRaidEnabled
                and AutoRaidToken == Token
                and State.Generation == Generation
                and UI.ScreenGui.Parent do
                local HasChipNow = GetChipTool() ~= nil
                if HasChipNow ~= ChipAlreadyPresent then
                    ChipAlreadyPresent = HasChipNow
                    UpdateRaidTypeButton()
                end

                if IsRaidActive() then
                    local Island, Count, NearestMob = RefreshRaidIsland()
                    local IslandText = Island and Island.Name or "unknown island"

                    if Count > 0 and Island and NearestMob then
                        local RaidWeapon = WeaponUtils and WeaponUtils.Equip
                            and WeaponUtils.Equip(Context.Config.FarmWeapon or "Melee")
                        if not RaidWeapon or RaidWeapon.Parent ~= LocalPlayer.Character then
                            if type(State.SetRaidAttackEnabled) == "function" then
                                State.SetRaidAttackEnabled(false)
                            end
                            SetStatus("Raid active • " .. IslandText
                                .. " • waiting for " .. tostring(Context.Config.FarmWeapon or "Melee") .. " weapon.")
                        else
                            if type(State.SetRaidAttackEnabled) == "function" then
                                State.SetRaidAttackEnabled(true, IsRaidTarget)
                            end
                            SetStatus("Raid active • " .. IslandText .. " • " .. tostring(Count) .. " target(s).")
                        end

                        local EnemyRoot = EnemyUtils and EnemyUtils.GetRoot and EnemyUtils.GetRoot(NearestMob)
                        local PlayerRoot = Movement and Movement.GetRoot and Movement.GetRoot()
                        if EnemyRoot and PlayerRoot
                            and (EnemyRoot.Position - PlayerRoot.Position).Magnitude > RAID_APPROACH_DISTANCE
                            and not MoveInProgress
                            and not (Movement.IsMoving and Movement.IsMoving()) then
                            MoveInProgress = true
                            task.spawn(function()
                                local Ok, Result = pcall(function()
                                    SetStatus("Raid active • moving to " .. IslandText .. "...")
                                    return Movement.MoveTo(
                                        EnemyRoot.Position + Vector3.new(0, 22, 0),
                                        300,
                                        true
                                    )
                                end)
                                MoveInProgress = false
                                if not Ok then
                                    warn("[BF Control] Raid island movement failed: " .. tostring(Result))
                                end
                            end)
                        end
                    else
                        if type(State.SetRaidAttackEnabled) == "function" then
                            State.SetRaidAttackEnabled(false)
                        end
                        SetStatus("Raid active • " .. IslandText .. " • waiting for next wave.")
                    end
                else
                    if type(State.SetRaidAttackEnabled) == "function" then
                        State.SetRaidAttackEnabled(false)
                    else
                        State.RaidAttackEnabled = false
                        State.RaidTargetFilter = nil
                    end

                    if os.clock() < RaidFinishedUntil then
                        SetStatus("Raid finished. Preparing the next chip...")
                    elseif GetChipTool() then
                        if os.clock() >= NextSummonAttemptAt and not SummonBusy then
                            StartRaidAttempt()
                        else
                            SetStatus("Special Microchip ready • waiting to summon.")
                        end
                    elseif os.clock() >= NextChipAttemptAt and not ChipPurchaseBusy then
                        local Ok, Message = PurchaseSelectedChip()
                        SetStatus(Message, not Ok)
                    else
                        SetStatus("Waiting for Special Microchip / purchase cooldown.")
                    end
                end

                task.wait(RAID_WORK_INTERVAL)
            end
        end)
    end

    -- Raid UI ---------------------------------------------------------------
    local ControlCard = Create("Frame", {
        Name = "RaidControlCard",
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 306),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(ControlCard, 6)
    AddStroke(ControlCard, Colors.Border, 0.35)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 9),
        Size = UDim2.new(1, -24, 0, 20),
        BackgroundTransparency = 1,
        Text = "RAID AUTOMATION",
        TextColor3 = Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, ControlCard)

    RaidTypeButton = Create("TextButton", {
        Name = "RaidType",
        Position = UDim2.fromOffset(12, 35),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Raid Type: " .. tostring(SelectedRaid) .. "  v",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
        ZIndex = 2,
    }, ControlCard)
    AddCorner(RaidTypeButton, 5)
    AddStroke(RaidTypeButton, Colors.Border, 0.3)

    ChoicePanel = Create("ScrollingFrame", {
        Name = "RaidTypeChoices",
        Position = UDim2.fromOffset(12, 69),
        Size = UDim2.new(1, -24, 0, 112),
        BackgroundColor3 = Colors.PanelHover,
        BorderColor3 = Colors.Border,
        BorderSizePixel = 1,
        Visible = false,
        Active = true,
        ClipsDescendants = true,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Colors.Muted,
        ZIndex = 5,
    }, ControlCard)
    AddCorner(ChoicePanel, 5)

    Create("UIListLayout", {
        FillDirection = Enum.FillDirection.Vertical,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
    }, ChoicePanel)

    local ChoiceOrder = 0
    local function AddRaidChoice(Name, IsAdvanced)
        ChoiceOrder = ChoiceOrder + 1
        local Button = Create("TextButton", {
            LayoutOrder = ChoiceOrder,
            Size = UDim2.new(1, -6, 0, 25),
            Position = UDim2.fromOffset(3, 0),
            BackgroundColor3 = Colors.Panel,
            BorderSizePixel = 0,
            Text = (IsAdvanced and "Advanced • " or "") .. Name,
            TextColor3 = Colors.Text,
            TextSize = 10,
            Font = Enum.Font.Gotham,
            AutoButtonColor = true,
            ZIndex = 6,
        }, ChoicePanel)
        AddCorner(Button, 4)
        Button.MouseButton1Click:Connect(function()
            SetSelectedRaid(Name)
        end)
    end

    for _, Name in ipairs(NormalRaids) do
        AddRaidChoice(Name, false)
    end
    for _, Name in ipairs(AdvancedRaids) do
        AddRaidChoice(Name, true)
    end

    RaidTypeButton.MouseButton1Click:Connect(function()
        if ChipAlreadyPresent then
            SetStatus("Use the carried chip before selecting a different Raid type.", true)
            return
        end
        ChoicePanel.Visible = not ChoicePanel.Visible
    end)

    local BuyChipButton = Create("TextButton", {
        Name = "BuyRaidChip",
        Position = UDim2.fromOffset(12, 190),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Buy Selected Microchip",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, ControlCard)
    AddCorner(BuyChipButton, 5)
    AddStroke(BuyChipButton, Colors.Border, 0.3)

    AutoRaidButton = Create("TextButton", {
        Name = "AutoRaid",
        Position = UDim2.fromOffset(12, 228),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Auto Raid: OFF",
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, ControlCard)
    AddCorner(AutoRaidButton, 5)
    AddStroke(AutoRaidButton, Colors.Border, 0.3)

    local ControlHint = Create("TextLabel", {
        Position = UDim2.fromOffset(12, 266),
        Size = UDim2.new(1, -24, 0, 31),
        BackgroundTransparency = 1,
        Text = "Sea 2/3 only • buys a chip if missing • Auto starts OFF.",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, ControlCard)

    local StatusCard = Create("Frame", {
        Name = "RaidStatusCard",
        Position = UDim2.fromOffset(12, 330),
        Size = UDim2.new(1, -24, 0, 102),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(StatusCard, 6)
    AddStroke(StatusCard, Colors.Border, 0.35)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -24, 0, 18),
        BackgroundTransparency = 1,
        Text = "RAID STATUS",
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, StatusCard)

    StatusLabel = Create("TextLabel", {
        Name = "RaidStatusText",
        Position = UDim2.fromOffset(12, 30),
        Size = UDim2.new(1, -24, 0, 60),
        BackgroundTransparency = 1,
        Text = RaidConfigError and ("Raid list unavailable: " .. RaidConfigError) or "Idle • Auto Raid is OFF.",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, StatusCard)

    RefreshAutoButton = function()
        AutoRaidButton.Text = AutoRaidEnabled and "Auto Raid: ON" or "Auto Raid: OFF"
        AutoRaidButton.TextColor3 = AutoRaidEnabled and Colors.Text or Colors.Muted
        AutoRaidButton.BackgroundColor3 = AutoRaidEnabled
            and Color3.fromRGB(70, 73, 80)
            or Colors.PanelHover
    end

    UpdateRaidTypeButton()

    BuyChipButton.MouseButton1Click:Connect(function()
        task.spawn(function()
            if GetChipTool() then
                ChipAlreadyPresent = true
                UpdateRaidTypeButton()
                SetStatus("Special Microchip is already in your inventory.")
                return
            end
            local Ok, Message = PurchaseSelectedChip()
            SetStatus(Message, not Ok)
        end)
    end)

    AutoRaidButton.MouseButton1Click:Connect(function()
        SetAutoRaid(not AutoRaidEnabled)
    end)

    -- Raid state events are the primary signal; the GUI timer is a fallback.
    if RaidRemote and RaidRemote:IsA("RemoteEvent") then
        local Connection = RaidRemote.OnClientEvent:Connect(function(Kind)
            if Kind == "StartTimer" then
                RaidEventState = true
                RaidEventAt = os.clock()
                RaidFinishedUntil = 0
                SetStatus("Raid started. Waiting for the first wave...")
            elseif Kind == "Finished" then
                RaidEventState = false
                RaidEventAt = os.clock()
                RaidFinishedUntil = os.clock() + FINISH_SETTLE_TIME
                CurrentRaidIsland = nil
                CurrentRaidMobCount = 0
                CurrentRaidNearestMob = nil
                if type(State.SetRaidAttackEnabled) == "function" then
                    State.SetRaidAttackEnabled(false)
                else
                    State.RaidAttackEnabled = false
                    State.RaidTargetFilter = nil
                end
                if Movement and Movement.Stop then
                    Movement.Stop()
                end
                MoveInProgress = false
                if not AutoRaidEnabled then
                    WaitForRaidToFinishAndRestore()
                    SetStatus("Raid finished. Waiting for the timer to clear before restoring Auto Farm.")
                else
                    SetStatus("Raid finished. Preparing the next chip.")
                end
            end
        end)
        if type(Context.KeepUIConnection) == "function" then
            Context.KeepUIConnection(Connection)
        end
    end

    if Enemies then
        local Connection = Enemies.ChildAdded:Connect(function(Model)
            if not AutoRaidEnabled then
                return
            end

            task.delay(0.12, function()
                if not AutoRaidEnabled or State.Generation ~= Generation or not IsRaidActive() then
                    return
                end

                RefreshRaidIsland()
                local RaidWeapon = WeaponUtils and WeaponUtils.Equip
                    and WeaponUtils.Equip(Context.Config.FarmWeapon or "Melee")
                if CurrentRaidMobCount > 0
                    and RaidWeapon
                    and RaidWeapon.Parent == LocalPlayer.Character
                    and type(State.SetRaidAttackEnabled) == "function" then
                    State.SetRaidAttackEnabled(true, IsRaidTarget)
                end
                if IsRaidTarget(Model) and type(State.RequestFastAttackCycle) == "function" then
                    State.RequestFastAttackCycle()
                end
            end)
        end)

        if type(Context.KeepUIConnection) == "function" then
            Context.KeepUIConnection(Connection)
        end
    end

    local CharacterConnection = LocalPlayer.CharacterAdded:Connect(function()
        if AutoRaidEnabled then
            MoveInProgress = false
            if Movement and Movement.Stop then
                Movement.Stop()
            end
        end
    end)
    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(CharacterConnection)
    end

    local function StopRaid()
        -- Reload cleanup must not resume Auto Farm while the old generation is invalidated.
        AutoFarmWasEnabled = false
        StopAutoRaid("Raid automation stopped for reload.")
        State.RaidAttackEnabled = false
        State.RaidTargetFilter = nil
        State.RaidAutomationEnabled = false
    end

    State.StopRaid = StopRaid

    if not RaidRemote then
        SetStatus("Raid RemoteEvent is unavailable; status detection may rely on Timer GUI.", true)
    elseif not Movement or not EnemyUtils then
        SetStatus("Movement or EnemyUtils module unavailable.", true)
    end

    RefreshAutoButton()

    return {
        SetAutoRaid = SetAutoRaid,
        Stop = StopRaid,
        IsRaidActive = IsRaidActive,
        IsRaidTarget = IsRaidTarget,
    }
end
