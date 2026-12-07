-- Blox Fruits | Client-side Enemy Grouping

return function(Context)
    local LocalPlayer = Context.LocalPlayer
    local Enemies = Context.Enemies

    local SimulationRadiusAttempted = false
    local LastBringAt = 0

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

    local function PrepareSimulationRadius()
        if SimulationRadiusAttempted then
            return
        end
        SimulationRadiusAttempted = true

        if type(sethiddenproperty) == "function" then
            pcall(sethiddenproperty, LocalPlayer, "SimulationRadius", 1000)
        elseif type(setsimulationradius) == "function" then
            pcall(setsimulationradius, 1000, 1000)
        end
    end

    local function GetRoot(Model)
        if not Model then
            return nil
        end
        local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart
        return Root and Root:IsA("BasePart") and Root or nil
    end

    local function Bring(Name, Anchor, MaxDistance, MaxTargets)
        if os.clock() - LastBringAt < 0.75 then
            return 0
        end

        local AnchorRoot = GetRoot(Anchor)
        if not AnchorRoot or not AnchorRoot.Parent then
            return 0
        end

        LastBringAt = os.clock()
        PrepareSimulationRadius()

        local DistanceLimit = math.clamp(tonumber(MaxDistance) or 300, 30, 1000)
        local Limit = math.clamp(math.floor(tonumber(MaxTargets) or #Offsets), 1, #Offsets)
        local AnchorPosition = AnchorRoot.Position
        local Moved = 0

        for _, Model in ipairs(Enemies:GetChildren()) do
            if Moved >= Limit then
                break
            end

            if Model ~= Anchor and Model:IsA("Model") and Model.Name == Name then
                local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                local Root = GetRoot(Model)

                if Humanoid and Humanoid.Health > 0 and Root
                    and (Root.Position - AnchorPosition).Magnitude <= DistanceLimit
                    and (Root.Position - AnchorPosition).Magnitude > 18 then

                    local Destination = CFrame.new(AnchorPosition + Offsets[Moved + 1])
                    local Success = pcall(function()
                        Model:PivotTo(Destination)
                    end)

                    if not Success then
                        Success = pcall(function()
                            Root.CFrame = Destination
                        end)
                    end

                    if Success then
                        Moved = Moved + 1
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
