-- Blox Fruits | Runtime Quest Data

return function(Context)
    local ReplicatedStorage = Context.ReplicatedStorage
    local Workspace = Context.Workspace

    local function SafeRequire(Module)
        if not Module or not Module:IsA("ModuleScript") then
            return nil
        end

        local Success, Result = pcall(require, Module)
        return Success and type(Result) == "table" and Result or nil
    end

    local Quests = SafeRequire(ReplicatedStorage:FindFirstChild("Quests"))
    local GuideModule = SafeRequire(ReplicatedStorage:FindFirstChild("GuideModule"))
    local DialoguesList = SafeRequire(ReplicatedStorage:FindFirstChild("DialoguesList"))

    local Entries = {}
    local QuestGivers = {}
    local QuestNPCNames = {}

    local ExcludedQuests = {
        BartiloQuest = true,
        CitizenQuest = true,
    }

    local function GetGuideNPCList()
        if not GuideModule then
            GuideModule = SafeRequire(ReplicatedStorage:FindFirstChild("GuideModule"))
        end

        local Data = GuideModule and GuideModule.Data
        local List = Data and Data.NPCList
        return type(List) == "table" and List or nil
    end

    local function SafeIndex(Table, Key)
        if type(Table) ~= "table" then
            return nil
        end

        local Success, Result = pcall(function()
            return Table[Key]
        end)

        return Success and Result or nil
    end

    local function SafeDialogue(Key)
        local Dialogue = SafeIndex(DialoguesList, Key)
        if type(Dialogue) == "table" then
            return Dialogue
        end

        local ShortName = tostring(Key):gsub("Quest%d*$", ""):gsub("Quest", "")
        Dialogue = SafeIndex(DialoguesList, ShortName)
        return type(Dialogue) == "table" and Dialogue or nil
    end

    local function ParseTask(Task)
        if type(Task) ~= "table" then
            return nil, nil
        end

        local MobName = nil
        local Count = nil
        local Found = 0

        for Name, Amount in pairs(Task) do
            if type(Name) == "string" then
                Found = Found + 1
                MobName = Name

                if type(Amount) == "table" then
                    Count = tonumber(Amount.Amount)
                else
                    Count = tonumber(Amount)
                end
            end
        end

        if Found ~= 1 or not MobName then
            return nil, nil
        end

        return MobName, math.max(1, math.floor(Count or 1))
    end

    local function FindNPC(Name)
        if type(Name) ~= "string" or Name == "" then
            return nil
        end

        local NPCsFolder = Workspace:FindFirstChild("NPCs")
        if not NPCsFolder then
            return nil
        end

        local Direct = NPCsFolder:FindFirstChild(Name)
        if Direct and Direct:IsA("Model") then
            return Direct
        end

        for _, Model in ipairs(NPCsFolder:GetChildren()) do
            if Model:IsA("Model") and string.lower(Model.Name) == string.lower(Name) then
                return Model
            end
        end

        return nil
    end

    local function GetInstancePart(Instance)
        if typeof(Instance) ~= "Instance" then
            return nil
        end

        if Instance:IsA("BasePart") then
            return Instance
        end

        if Instance:IsA("Model") then
            return Instance.PrimaryPart
                or Instance:FindFirstChild("HumanoidRootPart")
                or Instance:FindFirstChildWhichIsA("BasePart")
        end

        return nil
    end

    local function GetGiverCFrame(Giver)
        if type(Giver) ~= "table" then
            return nil
        end

        local Part = GetInstancePart(Giver.Instance)
        if Part then
            return Part.CFrame
        end

        local Position = Giver.Position
        if typeof(Position) == "CFrame" then
            return Position
        elseif typeof(Position) == "Vector3" then
            return CFrame.new(Position)
        elseif type(Position) == "table" then
            local X = tonumber(Position.X or Position.x or Position[1])
            local Y = tonumber(Position.Y or Position.y or Position[2])
            local Z = tonumber(Position.Z or Position.z or Position[3])
            if X and Y and Z then
                return CFrame.new(X, Y, Z)
            end
        end

        local Model = FindNPC(Giver.Name)
        if Model then
            local Success, Pivot = pcall(function()
                return Model:GetPivot()
            end)
            return Success and Pivot or nil
        end

        return nil
    end

    local function AddQuestGiver(QuestName, Giver)
        if type(QuestName) ~= "string" or type(Giver) ~= "table" then
            return
        end

        QuestGivers[QuestName] = QuestGivers[QuestName] or {}
        QuestGivers[QuestName][#QuestGivers[QuestName] + 1] = Giver

        if Giver.Name and not QuestNPCNames[QuestName] then
            QuestNPCNames[QuestName] = Giver.Name
        end
    end

    local function BuildNPCMappings()
        table.clear(QuestGivers)
        table.clear(QuestNPCNames)

        -- Primary source: GuideModule maps actual NPC instances to InternalQuestName and Position.
        local NPCList = GetGuideNPCList()
        if NPCList and Quests then
            for InstanceKey, NPCData in pairs(NPCList) do
                if type(NPCData) == "table" then
                    local InternalName = NPCData.InternalQuestName
                    if type(InternalName) == "string" and Quests[InternalName] then
                        AddQuestGiver(InternalName, {
                            Instance = InstanceKey,
                            Name = type(NPCData.NPCName) == "string" and NPCData.NPCName or nil,
                            Position = NPCData.Position,
                        })
                    end
                end
            end
        end

        -- Fallback for versions that expose dialogue mappings but not GuideModule NPC data.
        if DialoguesList and Quests then
            for QuestName in pairs(Quests) do
                if not QuestGivers[QuestName] then
                    local Dialogue = SafeDialogue(QuestName)
                    local NPCName = Dialogue and (Dialogue.Title or Dialogue._title)

                    if type(NPCName) == "string" and NPCName ~= "" and NPCName ~= "Quest" then
                        AddQuestGiver(QuestName, {
                            Name = NPCName,
                            Instance = FindNPC(NPCName),
                        })
                    end
                end
            end

            for _, Dialogue in pairs(DialoguesList) do
                if type(Dialogue) == "table" then
                    local NPCName = Dialogue.Title or Dialogue._title
                    local InternalName = Dialogue.InternalQuestName

                    if type(NPCName) == "string"
                        and type(InternalName) == "string"
                        and Quests[InternalName]
                        and not QuestGivers[InternalName] then
                        AddQuestGiver(InternalName, {
                            Name = NPCName,
                            Instance = FindNPC(NPCName),
                        })
                    end
                end
            end
        end
    end

    local function BuildEntries()
        table.clear(Entries)

        if not Quests then
            Quests = SafeRequire(ReplicatedStorage:FindFirstChild("Quests"))
        end
        if not DialoguesList then
            DialoguesList = SafeRequire(ReplicatedStorage:FindFirstChild("DialoguesList"))
        end

        if not Quests then
            return
        end

        BuildNPCMappings()

        for QuestName, Tiers in pairs(Quests) do
            if not ExcludedQuests[QuestName]
                and type(Tiers) == "table"
                and QuestGivers[QuestName] then

                for Slot, Tier in ipairs(Tiers) do
                    if type(Tier) == "table" then
                        local Min = tonumber(Tier.LevelReq)
                        local MobName, Count = ParseTask(Tier.Task)

                        if Min and MobName then
                            Entries[#Entries + 1] = {
                                Min = math.floor(Min),
                                Quest = QuestName,
                                Slot = Slot,
                                Mob = MobName,
                                Count = Count,
                                IsBoss = Tier.IsBoss == true or Tier.Boss == true or Count == 1,
                                NPC = QuestNPCNames[QuestName],
                                Title = tostring(Tier.Name or MobName),
                            }
                        end
                    end
                end
            end
        end

        table.sort(Entries, function(A, B)
            if A.Min == B.Min then
                return A.Quest < B.Quest
            end
            return A.Min < B.Min
        end)
    end

    local function SelectGiver(QuestName, Origin)
        local Givers = QuestGivers[QuestName]
        if not Givers then
            return nil
        end

        local BestGiver = nil
        local BestDistance = math.huge

        for _, Giver in ipairs(Givers) do
            local Destination = GetGiverCFrame(Giver)
            if Destination then
                local Distance = Origin and (Destination.Position - Origin).Magnitude or 0
                if not BestGiver or Distance < BestDistance then
                    BestGiver = Giver
                    BestDistance = Distance
                end
            end
        end

        return BestGiver or Givers[1]
    end

    BuildEntries()

    local function GetBestQuest(Level, Origin, ExcludedMobs)
        Level = tonumber(Level) or 1

        for Index = #Entries, 1, -1 do
            local Entry = Entries[Index]
            if Level >= Entry.Min and not (ExcludedMobs and ExcludedMobs[Entry.Mob]) then
                local Result = table.clone(Entry)
                Result.QuestGiver = SelectGiver(Entry.Quest, Origin)

                if Result.QuestGiver then
                    Result.NPC = Result.QuestGiver.Name or Result.NPC
                    return Result
                end
            end
        end

        return nil
    end

    local function GetQuestDestination(Target)
        if type(Target) ~= "table" then
            return nil
        end

        local Giver = Target.QuestGiver
        local Destination = GetGiverCFrame(Giver)

        if not Destination then
            local Model = FindNPC(Target.NPC)
            if Model then
                local Success, Pivot = pcall(function()
                    return Model:GetPivot()
                end)
                Destination = Success and Pivot or nil
            end
        end

        if not Destination then
            return nil
        end

        local Part = Giver and GetInstancePart(Giver.Instance)
        if Part then
            return CFrame.new(
                Destination.Position + Destination.LookVector * 4 + Vector3.new(0, 2, 0)
            )
        end

        return CFrame.new(Destination.Position + Vector3.new(0, 2, 0))
    end

    return {
        IsReady = function()
            return Quests ~= nil and #Entries > 0
        end,
        GetError = function()
            if not Quests then
                return "ReplicatedStorage.Quests unavailable"
            end
            if not GetGuideNPCList() and not DialoguesList then
                return "GuideModule NPC list unavailable"
            end
            if #Entries == 0 then
                return "No regular level quests could be resolved"
            end
            return nil
        end,
        GetBestQuest = GetBestQuest,
        GetQuestDestination = GetQuestDestination,
        GetEntries = function()
            return Entries
        end,
        FindNPC = FindNPC,
        ParseTask = ParseTask,
        Refresh = BuildEntries,
    }
end
