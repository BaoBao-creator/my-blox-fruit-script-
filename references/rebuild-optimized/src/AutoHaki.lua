-- Blox Fruits | Automatic Armament Haki (Buso)
-- Requests Buso only while the character marker is absent.

return function(Context)
    local LocalPlayer = assert(Context.LocalPlayer, "AutoHaki requires LocalPlayer.")
    local CommF = assert(Context.CommF, "AutoHaki requires CommF.")
    local State = assert(Context.State, "AutoHaki requires the runtime State.")
    local Config = assert(Context.Config, "AutoHaki requires Config.")
    local SpawnTracked = assert(Context.SpawnTracked, "AutoHaki requires tracked worker spawning.")
    local RegisterCleanup = assert(Context.RegisterCleanup, "AutoHaki requires cleanup registration.")
    local Generation = Context.Generation

    local RETRY_DELAY = 5
    local CHECK_INTERVAL = 0.5
    local NextAttemptAt = 0
    local destroyed = false

    local function HasBuso(character)
        return character ~= nil
            and character.Parent ~= nil
            and character:FindFirstChild("HasBuso") ~= nil
    end

    local Controller = {}

    function Controller:IsEnabled()
        return not destroyed and Config.AutoHakiEnabled == true
    end

    function Controller:Destroy()
        if destroyed then return false end
        destroyed = true
        return true
    end

    RegisterCleanup(function()
        Controller:Destroy()
    end)

    SpawnTracked(function()
        while not destroyed and State.Generation == Generation and not State.IsShuttingDown do
            if Config.AutoHakiEnabled == true then
                local character = LocalPlayer.Character
                if character and character:FindFirstChildOfClass("Humanoid")
                    and not HasBuso(character) and os.clock() >= NextAttemptAt then
                    NextAttemptAt = os.clock() + RETRY_DELAY
                    local success, result = pcall(function()
                        return CommF:InvokeServer("Buso")
                    end)
                    if not success then
                        State.AutoHakiLastError = tostring(result)
                        warn("[BF Auto Haki] Buso request failed: " .. tostring(result))
                    else
                        State.AutoHakiLastError = nil
                    end
                end
            end
            task.wait(CHECK_INTERVAL)
        end
    end)

    return Controller
end
