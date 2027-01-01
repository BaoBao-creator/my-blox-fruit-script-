-- Blox Fruits | Auto Stat
-- Allocates available stat points in the configured priority order.

return function(Context)
    local Config = assert(Context.Config, "AutoStat requires Config.")
    local Settings = assert(Context.Settings, "AutoStat requires Settings.")
    local State = assert(Context.State, "AutoStat requires State.")
    local LocalPlayer = assert(Context.LocalPlayer, "AutoStat requires LocalPlayer.")
    local CommF = assert(Context.CommF, "AutoStat requires CommF.")
    local SpawnTracked = assert(Context.SpawnTracked, "AutoStat requires tracked worker spawning.")
    local RegisterCleanup = assert(Context.RegisterCleanup, "AutoStat requires cleanup registration.")
    local Section = assert(Context.MiscUI and Context.MiscUI.StatSection,
        "AutoStat requires the Misc Stat section.")
    local Generation = Context.Generation

    local STAT_OPTIONS = { "Melee", "Defense", "Sword", "Gun", "Blox Fruit", "None" }
    local DEFAULT_PRIORITY = { "Melee", "Defense", "Sword" }
    local function ToInternalStat(value)
        return value == "Blox Fruit" and "Demon Fruit" or value
    end
    local function ToDisplayStat(value)
        return value == "Demon Fruit" and "Blox Fruit" or value
    end

    local function CopyPriority(source)
        return {
            source[1] or DEFAULT_PRIORITY[1],
            source[2] or DEFAULT_PRIORITY[2],
            source[3] or DEFAULT_PRIORITY[3],
        }
    end

    Config.AutoStatEnabled = false
    Config.AutoStatAmount = math.clamp(
        math.floor(tonumber(Config.AutoStatAmount) or 1), 1, 1000
    )
    Config.AutoStatPriority = CopyPriority(Config.AutoStatPriority or DEFAULT_PRIORITY)

    local statusLabel = Section:Label({ Text = "OFF" })
    local statToggle = Section:Toggle({
        Name = "Auto Stat",
        Default = false,
        Callback = function(enabled)
            Config.AutoStatEnabled = enabled == true
            statusLabel:SetText(Config.AutoStatEnabled and "WAITING..." or "OFF")
        end,
    })
    local amountInput
    amountInput = Section:Input({
        Name = "Points / Batch",
        Placeholder = "1 - 1000",
        Default = tostring(Config.AutoStatAmount),
        Callback = function(value)
            local amount = tonumber(value)
            if not amount or amount ~= amount then
                amountInput:SetValue(tostring(Config.AutoStatAmount))
                return
            end
            Config.AutoStatAmount = math.clamp(math.floor(amount), 1, 1000)
            Settings:SetAutoStatAmount(Config.AutoStatAmount)
            amountInput:SetValue(tostring(Config.AutoStatAmount))
        end,
    })

    local priorityDropdowns = {}
    local destroyed = false
    local function RefreshPriority(index, value)
        local selected = ToInternalStat(value)
        local previous = Config.AutoStatPriority[index]
        if selected ~= "None" then
            for otherIndex = 1, 3 do
                if otherIndex ~= index and Config.AutoStatPriority[otherIndex] == selected then
                    priorityDropdowns[index]:SetValue(ToDisplayStat(previous))
                    return
                end
            end
        end

        local nextPriority = CopyPriority(Config.AutoStatPriority)
        nextPriority[index] = selected
        Config.AutoStatPriority = nextPriority
        Settings:SetAutoStatPriority(nextPriority)
    end

    for index = 1, 3 do
        local initialValue = ToDisplayStat(Config.AutoStatPriority[index])
        priorityDropdowns[index] = Section:Dropdown({
            Name = "Priority " .. tostring(index),
            Options = STAT_OPTIONS,
            Default = initialValue,
            Callback = function(value)
                RefreshPriority(index, value)
            end,
        })
    end

    local function GetAvailableStatPoints()
        local data = LocalPlayer:FindFirstChild("Data")
        local points = data and data:FindFirstChild("Points")
        if not points or not (points:IsA("IntValue") or points:IsA("NumberValue")) then
            return nil
        end
        local value = tonumber(points.Value)
        return value and math.max(0, math.floor(value)) or nil
    end

    local function SendAmount(stat, amount)
        local before = GetAvailableStatPoints()
        if not before or before <= 0 then
            return false, nil, 0
        end

        local requested = math.min(amount, before)
        local success, errorMessage = pcall(function()
            CommF:InvokeServer("AddPoint", stat, requested)
        end)
        if not success then
            return false, errorMessage, 0
        end

        task.wait(0.35)
        local after = GetAvailableStatPoints()
        if after and after < before then
            return true, nil, before - after
        end
        return false, nil, 0
    end

    local function TryAddStat(stat, batchAmount)
        local available = GetAvailableStatPoints()
        if not available or available <= 0 then
            return false, nil, 0
        end

        local progress, errorMessage, added = SendAmount(stat, math.min(batchAmount, available))
        if progress or errorMessage or batchAmount <= 1 then
            return progress, errorMessage, added
        end

        if (GetAvailableStatPoints() or 0) <= 0 then
            return false, nil, 0
        end
        return SendAmount(stat, 1)
    end

    local Controller = {
        Toggle = statToggle,
        AmountInput = amountInput,
        PriorityDropdowns = priorityDropdowns,
        StatusLabel = statusLabel,
    }

    function Controller:SetEnabled(enabled)
        Config.AutoStatEnabled = enabled == true
        statToggle:SetValue(Config.AutoStatEnabled)
        statusLabel:SetText(Config.AutoStatEnabled and "WAITING..." or "OFF")
        return true
    end

    function Controller:Destroy()
        if destroyed then return false end
        destroyed = true
        Config.AutoStatEnabled = false
        if statToggle and not statToggle:IsDestroyed() then
            statToggle:SetValue(false)
        end
        if statusLabel and not statusLabel:IsDestroyed() then
            statusLabel:SetText("OFF")
        end
        return true
    end

    RegisterCleanup(function()
        Controller:Destroy()
    end)

    SpawnTracked(function()
        while not destroyed and State.Generation == Generation and not State.IsShuttingDown do
            local available = GetAvailableStatPoints()
            if not Config.AutoStatEnabled then
                statusLabel:SetText(available == nil and "WAITING..." or string.format("%d POINTS", available))
                task.wait(0.5)
                continue
            end

            if available == nil then
                statusLabel:SetText("WAITING...")
                task.wait(0.5)
                continue
            end
            if available <= 0 then
                statusLabel:SetText("NO POINTS")
                task.wait(1)
                continue
            end

            local madeProgress = false
            local hadError = nil
            local batchAmount = math.clamp(math.floor(tonumber(Config.AutoStatAmount) or 1), 1, 1000)
            for index = 1, 3 do
                if not Config.AutoStatEnabled then
                    break
                end

                local stat = Config.AutoStatPriority[index]
                if stat and stat ~= "None" then
                    local progress, errorMessage, added = TryAddStat(stat, batchAmount)
                    if errorMessage then
                        hadError = errorMessage
                        break
                    end
                    if progress then
                        madeProgress = true
                        statusLabel:SetText(string.format("%s +%d", ToDisplayStat(stat), added))
                        break
                    end
                end
                if (GetAvailableStatPoints() or 0) <= 0 then
                    break
                end
            end

            if hadError then
                statusLabel:SetText("FAILED")
                warn("[BF Auto Stat] AddPoint failed: " .. tostring(hadError))
                task.wait(1)
            elseif not madeProgress then
                local remaining = GetAvailableStatPoints()
                statusLabel:SetText(remaining == nil and "WAITING..." or "NO CHANGE")
                task.wait(1)
            else
                task.wait(0.05)
            end
        end
    end)

    return Controller
end
