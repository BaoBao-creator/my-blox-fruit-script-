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
    local DialoguesList = SafeRequire(ReplicatedStorage:FindFirstChild("DialoguesList"))
    local Entries = {}
    local QuestNPCNames = {}

    local ExcludedQuests = {
        BartiloQuest = true,
        CitizenQuest = true,
    }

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

        -- Resolve the folder at call time so startup before NPC streaming is safe.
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

    local function BuildNPCMappings()
        table.clear(QuestNPCNames)

        if not Quests or not DialoguesList then
            return
        end

        for QuestName in pairs(Quests) do
            local Dialogue = SafeDialogue(QuestName)
            local NPCName = Dialogue and (Dialogue.Title or Dialogue._title)

            if type(NPCName) == "string" and NPCName ~= "" and NPCName ~= "Quest" then
                QuestNPCNames[QuestName] = NPCName
            end
        end

        -- Some quest givers expose their internal quest key directly in DialoguesList.
        for _, Dialogue in pairs(DialoguesList) do
            if type(Dialogue) == "table" then
                local NPCName = Dialogue.Title or Dialogue._title
                local InternalName = Dialogue.InternalQuestName

                if type(NPCName) == "string"
                    and type(InternalName) == "string"
                    and Quests[InternalName] then
                    QuestNPCNames[InternalName] = NPCName
                end
            end
        end

        -- Runtime NPCManager callbacks are a fallback for quest givers not indexed by dialogue key.
        local NPCManager = ReplicatedStorage:FindFirstChild("NPCManager")
        local NPCListModule = NPCManager and NPCManager:FindFirstChild("NPCList")
        local NPCList = SafeRequire(NPCListModule)
        local List = NPCList and NPCList.List

        if type(List) == "table" then
            for NPCName, NPCData in pairs(List) do
                if type(NPCData) == "table" and type(NPCData.DialogueCallback) == "function" then
                    local Success, Dialogue = pcall(NPCData.DialogueCallback)
                    local InternalName = Success and type(Dialogue) == "table"
                        and Dialogue.InternalQuestName or nil

                    if type(InternalName) == "string" and Quests[InternalName] then
                        QuestNPCNames[InternalName] = tostring(NPCName)
                    end
                end
            end
        end
    end

    local function BuildEntries()
        table.clear(Entries)

        -- Retry discovery if these replicated modules were not ready during script startup.
        if not Quests then
            Quests = SafeRequire(ReplicatedStorage:FindFirstChild("Quests"))
        end
        if not DialoguesList then
            DialoguesList = SafeRequire(ReplicatedStorage:FindFirstChild("DialoguesList"))
        end

        if not Quests or not DialoguesList then
            return
        end

        BuildNPCMappings()

        for QuestName, Tiers in pairs(Quests) do
            if not ExcludedQuests[QuestName] and type(Tiers) == "table" then
                local NPCName = QuestNPCNames[QuestName]

                for Slot, Tier in ipairs(Tiers) do
                    if type(Tier) == "table" then
                        local Min = tonumber(Tier.LevelReq)
                        local MobName, Count = ParseTask(Tier.Task)

                        if Min and MobName and NPCName then
                            Entries[#Entries + 1] = {
                                Min = math.floor(Min),
                                Quest = QuestName,
                                Slot = Slot,
                                Mob = MobName,
                                Count = Count,
                                NPC = NPCName,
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

    BuildEntries()

    local function GetBestQuest(Level)
        Level = tonumber(Level) or 1

        for Index = #Entries, 1, -1 do
            local Entry = Entries[Index]
            if Level >= Entry.Min then
                local NPCModel = FindNPC(Entry.NPC)
                if NPCModel then
                    local Result = table.clone(Entry)
                    Result.NPCModel = NPCModel
                    return Result
                end
            end
        end

        return nil
    end

    return {
        IsReady = function()
            return Quests ~= nil and DialoguesList ~= nil and #Entries > 0
        end,
        GetError = function()
            if not Quests then
                return "ReplicatedStorage.Quests unavailable"
            end
            if not DialoguesList then
                return "ReplicatedStorage.DialoguesList unavailable"
            end
            if #Entries == 0 then
                return "No regular level quests could be resolved"
            end
            return nil
        end,
        GetBestQuest = GetBestQuest,
        GetEntries = function()
            return Entries
        end,
        FindNPC = FindNPC,
        ParseTask = ParseTask,
        Refresh = BuildEntries,
    }
end
