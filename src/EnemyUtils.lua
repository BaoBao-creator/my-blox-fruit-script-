-- Shared enemy target lookup used by Fast Attack.
-- The former Auto Farm helpers are preserved under archive/auto-farm-level-v1/.

return function(Context)
    local Enemies = Context.Enemies

    local function GetTargetParts(Origin, Range, NameFilter)
        local Targets = {}
        local RangeSquared = Range * Range

        for _, Model in ipairs(Enemies:GetChildren()) do
            if Model:IsA("Model") and (not NameFilter or Model.Name == NameFilter) then
                local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart

                if Humanoid and Humanoid.Health > 0 and Root and Root:IsA("BasePart") then
                    local Offset = Root.Position - Origin
                    if Offset:Dot(Offset) <= RangeSquared then
                        Targets[#Targets + 1] = Root
                    end
                end
            end
        end

        return Targets
    end

    return {
        GetTargetParts = GetTargetParts,
    }
end
