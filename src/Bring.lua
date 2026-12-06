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

        -- Optional executor APIs; bring still runs best-effort if neither exists.
        if type(sethiddenproperty) == "function" then
            pcall(sethiddenproperty, LocalPlayer, "SimulationRadius", 1000)
        elseif type(setsimulationradius) == "function" then
            pcall(setsimulationradius, 1000, 1000)
        end
    end

    local function Bring(Name, PlayerRoot, MaxDistance, MaxTargets)
        if not PlayerRoot or not PlayerRoot.Parent then
            return 0
        end

        -- Guard the shared service so callers cannot accidentally spam model moves.
        if os.clock() - LastBringAt < 0.75 then
            return 0
        end
        LastBringAt = os.clock()

        PrepareSimulationRadius()

        local DistanceLimit = math.clamp(tonumber(MaxDistance) or 350, 30, 1000)
        local Limit = math.clamp(math.floor(tonumber(MaxTargets) or 12), 1, 30)
        local Moved = 0

        for _, Model in ipairs(Enemies:GetChildren()) do
            if Moved >= Limit then
                break
            end

            if Model:IsA("Model") and Model.Name == Name then
                local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart

                if Humanoid and Humanoid.Health > 0 and Root and Root:IsA("BasePart")
                    and (Root.Position - PlayerRoot.Position).Magnitude <= DistanceLimit then

                    local Column = Moved % 4
                    local Row = math.floor(Moved / 4)
                    local Offset = CFrame.new((Column - 1.5) * 5, 0, -8 - Row * 5)
                    local Destination = PlayerRoot.CFrame * Offset

                    local Success = pcall(function()
                        Model:PivotTo(Destination)
                    end)

                    if not Success then
                        pcall(function()
                            Root.CFrame = Destination
                        end)
                    end

                    Moved = Moved + 1
                end
            end
        end

        return Moved
    end

    return {
        Bring = Bring,
    }
end
