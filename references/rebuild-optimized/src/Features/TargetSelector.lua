-- Pure target-selection policy shared by Fast Attack and its tests.

return function(Context)
    assert(type(Context) == "table", "TargetSelector requires a shared Context.")

    local TargetSelector = {}

    function TargetSelector.Select(candidates, prioritySet)
        if type(candidates) ~= "table" then
            return nil
        end

        prioritySet = type(prioritySet) == "table" and prioritySet or nil
        local priorityLookup = {}

        if prioritySet then
            -- The script-owned list is an array of NPC names. Also accept a
            -- name-keyed set so feature modules can use either representation.
            for key, value in pairs(prioritySet) do
                if type(key) == "number" and type(value) == "string" then
                    priorityLookup[value] = true
                elseif type(key) == "string" and value == true then
                    priorityLookup[key] = true
                end
            end
        end

        local nearest
        local nearestPriority

        for _, candidate in ipairs(candidates) do
            if type(candidate) == "table"
                and type(candidate.DistanceSquared) == "number"
                and candidate.DistanceSquared >= 0 then

                local name = candidate.Name
                if type(name) ~= "string" and candidate.Model then
                    name = candidate.Model.Name
                end

                local isPriority = type(name) == "string"
                    and priorityLookup[name] == true

                if not nearest or candidate.DistanceSquared < nearest.DistanceSquared then
                    nearest = candidate
                end

                if isPriority and (not nearestPriority
                    or candidate.DistanceSquared < nearestPriority.DistanceSquared) then
                    nearestPriority = candidate
                end
            end
        end

        return nearestPriority or nearest
    end

    return TargetSelector
end
