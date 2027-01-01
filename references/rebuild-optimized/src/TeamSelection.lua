-- Blox Fruits | Team Selection
-- Auto-selects a saved preference only when unassigned; manual actions can switch either way.

return function(Context)
    local LocalPlayer = assert(Context.LocalPlayer, "TeamSelection requires LocalPlayer.")
    local CommF = assert(Context.CommF, "TeamSelection requires CommF.")
    local Settings = assert(Context.Settings, "TeamSelection requires Settings.")
    local SpawnTracked = assert(Context.SpawnTracked, "TeamSelection requires tracked workers.")
    local State = assert(Context.State, "TeamSelection requires the runtime State.")

    local VALID_TEAMS = {
        Marines = true,
        Pirates = true,
    }
    local MAX_ATTEMPTS = 2
    local TEAM_ASSIGNMENT_TIMEOUT = 4
    local RETRY_DELAY = 1
    local requestGeneration = 0

    local Controller = {}

    local function IsEnabled()
        return Settings.Values.AutoSelectTeamEnabled == true
    end

    local function IsCurrent(generation)
        return not State.IsShuttingDown
            and requestGeneration == generation
            and IsEnabled()
    end

    local function RequestTeam(team)
        if not VALID_TEAMS[team] then
            return false, "Unsupported team."
        end

        local success, result = pcall(function()
            return CommF:InvokeServer("SetTeam2", team)
        end)
        if not success then
            warn("[BF Team] Could not request " .. team .. ": " .. tostring(result))
            return false, result
        end

        return true, result
    end

    local function StartSelection()
        if not IsEnabled() or LocalPlayer.Team ~= nil or State.IsShuttingDown then
            return false
        end

        requestGeneration = requestGeneration + 1
        local generation = requestGeneration

        local thread = SpawnTracked(function()
            local team = Settings.Values.AutoSelectTeam
            if not VALID_TEAMS[team] then
                team = "Marines"
            end

            for attempt = 1, MAX_ATTEMPTS do
                if not IsCurrent(generation) or LocalPlayer.Team ~= nil then
                    return
                end

                RequestTeam(team)

                local deadline = os.clock() + TEAM_ASSIGNMENT_TIMEOUT
                while os.clock() < deadline do
                    if not IsCurrent(generation) or LocalPlayer.Team ~= nil then
                        return
                    end
                    task.wait(0.15)
                end

                if attempt < MAX_ATTEMPTS then
                    task.wait(RETRY_DELAY)
                end
            end

            if IsCurrent(generation) and LocalPlayer.Team == nil then
                warn("[BF Team] The server did not assign " .. team .. " after the selection requests.")
            end
        end)

        return thread ~= nil
    end

    function Controller:Start()
        return StartSelection()
    end

    function Controller:SetEnabled(enabled)
        assert(type(enabled) == "boolean", "Auto Select Team must be a boolean.")
        requestGeneration = requestGeneration + 1
        Settings:SetAutoSelectTeamEnabled(enabled)

        if enabled then
            return StartSelection()
        end

        return true
    end

    function Controller:SetPreferredTeam(team)
        assert(VALID_TEAMS[team], "Preferred team must be Marines or Pirates.")
        Settings:SetAutoSelectTeam(team)

        -- A changed preference takes effect immediately only if no team is assigned.
        if IsEnabled() and LocalPlayer.Team == nil then
            return StartSelection()
        end
        return true
    end

    function Controller:SelectTeam(team)
        assert(VALID_TEAMS[team], "Team must be Marines or Pirates.")

        -- A manual choice supersedes any pending automatic request and always
        -- reaches the server, even when the player currently belongs to the other team.
        requestGeneration = requestGeneration + 1
        return RequestTeam(team)
    end

    return Controller
end
