-- Blox Fruits | Shared Enemy Bring Service

return function(Context)
    local LocalPlayer = Context.LocalPlayer
    local Enemies = Context.Enemies

    local SimulationRadiusAttempted = false
    local LastBringAt = 0

    local function PrepareSimulationRadius()
        if SimulationRadiusAttempted then
            return
        end
        SimulationRadiusAttempted = true

        -- Optional executor APIs; bring remains best-effort without them.
        if type(sethiddenproperty) == "function" then
            pcall(sethiddenproperty, LocalPlayer, "SimulationRadius", 1000)
        elseif type(setsimulationradius) == "function" then
            pcall(setsimulationradius, 1000, 1000)
        end
    end

    local function GetRoot(Anchor)
        if typeof(Anchor) ~= "Instance" then
            return nil
        end

        if Anchor:IsA("BasePart") then
            return Anchor
        end

        if Anchor:IsA("Model") then
            local Root = Anchor:FindFirstChild("HumanoidRootPart") or Anchor.PrimaryPart
            if Root and Root:IsA("BasePart") then
                return Root
            end
        end

        return nil
    end

    -- Enemies are placed in a compact ring/grid around the selected anchor.
    local Offsets = {
        Vector3.new(-6, 0, -6),
        Vector3.new(0, 0, -8),
        Vector3.new(6, 0, -6),
        Vector3.new(8, 0, 0),
        Vector3.new(6, 0, 6),
        Vector3.new(0, 0, 8),
        Vector3.new(-6, 0, 6),
        Vector3.new(-8, 0, 0),
        Vector3.new(-12, 0, -10),
        Vector3.new(0, 0, -13),
        Vector3.new(12, 0, -10),
        Vector3.new(0, 0, 13),
    }

    local function Bring(Name, Anchor, MaxDistance, MaxTargets)
        local AnchorRoot = GetRoot(Anchor)
        if not AnchorRoot or not AnchorRoot.Parent then
            return 0
        end

        if os.clock() - LastBringAt < 0.75 then
            return 0
        end
        LastBringAt = os.clock()

        PrepareSimulationRadius()

        local DistanceLimit = math.clamp(tonumber(MaxDistance) or 350, 30, 1000)
        local Limit = math.clamp(math.floor(tonumber(MaxTargets) or #Offsets), 1, #Offsets)
        local Moved = 0
        local AnchorPosition = AnchorRoot.Position

        for _, Model in ipairs(Enemies:GetChildren()) do
            if Moved >= Limit then
                break
            end

            if Model ~= Anchor and Model:IsA("Model") and Model.Name == Name then
                local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart

                if Humanoid and Humanoid.Health > 0 and Root and Root:IsA("BasePart")
                    and (Root.Position - AnchorPosition).Magnitude <= DistanceLimit then

                    Moved = Moved + 1
                    local Destination = CFrame.new(AnchorPosition + Offsets[Moved])

                    local Success = pcall(function()
                        Model:PivotTo(Destination)
                    end)

                    if not Success then
                        pcall(function()
                            Root.CFrame = Destination
                        end)
                    end
                end
            end
        end

        return Moved
    end

    return {
        Bring = Bring,
    }
end
