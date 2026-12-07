-- Shared enemy target lookup used by Fast Attack.

return function(Context)
    local Enemies = Context.Enemies

    local function GetTargets(Origin, Range, Limit)
        local Targets = {}
        local RangeSquared = Range * Range

        for _, Model in ipairs(Enemies:GetChildren()) do
            if Model:IsA("Model") then
                local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                local RootPart = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart
                local HitPart = Model:FindFirstChild("Head") or RootPart

                if Humanoid
                    and Humanoid.Health > 0
                    and RootPart
                    and RootPart:IsA("BasePart")
                    and HitPart
                    and HitPart:IsA("BasePart") then
                    local Offset = RootPart.Position - Origin
                    local DistanceSquared = Offset:Dot(Offset)

                    if DistanceSquared <= RangeSquared then
                        Targets[#Targets + 1] = {
                            Model = Model,
                            Humanoid = Humanoid,
                            RootPart = RootPart,
                            HitPart = HitPart,
                            DistanceSquared = DistanceSquared,
                        }
                    end
                end
            end
        end

        table.sort(Targets, function(A, B)
            return A.DistanceSquared < B.DistanceSquared
        end)

        if Limit then
            Limit = math.max(1, math.floor(Limit))
            for Index = #Targets, Limit + 1, -1 do
                Targets[Index] = nil
            end
        end

        return Targets
    end

    -- Compatibility helper for modules that only need root parts.
    local function GetTargetParts(Origin, Range, NameFilter)
        local Targets = {}
        local RangeSquared = Range * Range

        for _, Model in ipairs(Enemies:GetChildren()) do
            if Model:IsA("Model") and (not NameFilter or Model.Name == NameFilter) then
                local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                local RootPart = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart

                if Humanoid and Humanoid.Health > 0 and RootPart and RootPart:IsA("BasePart") then
                    local Offset = RootPart.Position - Origin
                    if Offset:Dot(Offset) <= RangeSquared then
                        Targets[#Targets + 1] = RootPart
                    end
                end
            end
        end

        return Targets
    end

    return {
        GetTargets = GetTargets,
        GetTargetParts = GetTargetParts,
    }
end
