-- Blox Fruits | Walk on Water and Noclip
-- Owns temporary world/character changes and restores them on shutdown.

return function(Context)
    local LocalPlayer = assert(Context.LocalPlayer, "MiscMovement requires LocalPlayer.")
    local Workspace = assert(Context.Workspace, "MiscMovement requires Workspace.")
    local RunService = assert(Context.RunService, "MiscMovement requires RunService.")
    local Config = assert(Context.Config, "MiscMovement requires Config.")
    local State = assert(Context.State, "MiscMovement requires State.")
    local KeepConnection = assert(Context.KeepUIConnection, "MiscMovement requires connection tracking.")
    local RegisterCleanup = assert(Context.RegisterCleanup, "MiscMovement requires cleanup registration.")
    local Generation = Context.Generation

    local PLATFORM_NAME = "BF_WaterWalkPlatform"
    local LEGACY_SUPPORT_NAME = "BF_WaterWalkSupport"
    local PLATFORM_SIZE = Vector3.new(100, 1, 100)
    local WATER_SURFACE_Y = 0
    local PLATFORM_CENTER_Y = WATER_SURFACE_Y - PLATFORM_SIZE.Y * 0.5
    local PLATFORM_RECENTER_DISTANCE = 35

    local platform = nil
    local platformCharacter = nil
    local noclipParts = setmetatable({}, { __mode = "k" })
    local noclipCharacter = nil
    local noclipDescendantConnection = nil
    local noclipActive = false
    local destroyed = false

    local function IsCurrent()
        return not destroyed and not State.IsShuttingDown
            and State.Generation == Generation
    end

    local function DestroyPlatform()
        if platform then
            pcall(function()
                platform:Destroy()
            end)
        end
        platform = nil
        platformCharacter = nil
    end

    local function RemoveLegacySupport(character)
        if not character then return end
        for _, descendant in ipairs(character:GetDescendants()) do
            if descendant.Name == LEGACY_SUPPORT_NAME then
                pcall(function()
                    descendant:Destroy()
                end)
            end
        end
    end

    for _, existing in ipairs(Workspace:GetChildren()) do
        if existing.Name == PLATFORM_NAME then
            pcall(function()
                existing:Destroy()
            end)
        end
    end
    RemoveLegacySupport(LocalPlayer.Character)

    local function CreatePlatform(character, root)
        DestroyPlatform()
        local newPlatform = Instance.new("Part")
        newPlatform.Name = PLATFORM_NAME
        newPlatform.Size = PLATFORM_SIZE
        newPlatform.Position = Vector3.new(root.Position.X, PLATFORM_CENTER_Y, root.Position.Z)
        newPlatform.Anchored = true
        newPlatform.CanCollide = true
        newPlatform.CanTouch = true
        newPlatform.CanQuery = true
        newPlatform.CastShadow = false
        newPlatform.Transparency = 1
        newPlatform.Parent = Workspace
        platform = newPlatform
        platformCharacter = character
    end

    local function TrackNoclipPart(part)
        if not part:IsA("BasePart") then return end
        if noclipParts[part] == nil then
            noclipParts[part] = part.CanCollide
        end
        if part.CanCollide then
            part.CanCollide = false
        end
    end

    local function RestoreNoclip()
        if noclipDescendantConnection then
            pcall(function() noclipDescendantConnection:Disconnect() end)
            noclipDescendantConnection = nil
        end
        for part, originalCanCollide in pairs(noclipParts) do
            if part and part.Parent then
                pcall(function()
                    part.CanCollide = originalCanCollide
                end)
            end
        end
        noclipParts = setmetatable({}, { __mode = "k" })
        noclipCharacter = nil
        noclipActive = false
    end

    local function ActivateNoclip(character)
        if noclipActive and noclipCharacter == character then return end
        RestoreNoclip()
        noclipCharacter = character
        noclipActive = true
        for _, descendant in ipairs(character:GetDescendants()) do
            TrackNoclipPart(descendant)
        end
        noclipDescendantConnection = character.DescendantAdded:Connect(TrackNoclipPart)
    end

    local waterSignal = RunService.PreSimulation or RunService.Heartbeat
    local waterConnection = waterSignal:Connect(function()
        if not IsCurrent() then
            DestroyPlatform()
            return
        end

        if Config.WalkOnWaterEnabled ~= true then
            DestroyPlatform()
            return
        end

        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not character or not root then
            DestroyPlatform()
            return
        end

        if platformCharacter ~= character or not platform or not platform.Parent then
            CreatePlatform(character, root)
        end

        local horizontalOffset = Vector3.new(
            root.Position.X - platform.Position.X,
            0,
            root.Position.Z - platform.Position.Z
        )
        if horizontalOffset.Magnitude >= PLATFORM_RECENTER_DISTANCE then
            platform.Position = Vector3.new(
                root.Position.X,
                PLATFORM_CENTER_Y,
                root.Position.Z
            )
        end
    end)

    local noclipConnection = RunService.Stepped:Connect(function()
        if not IsCurrent() then
            RestoreNoclip()
            return
        end

        local character = LocalPlayer.Character
        local shouldEnable = Config.NoclipEnabled == true or Config.AutoFarmEnabled == true

        if noclipActive and noclipCharacter ~= character then
            RestoreNoclip()
        end

        if shouldEnable and character then
            if not noclipActive then
                ActivateNoclip(character)
            end
        elseif noclipActive then
            RestoreNoclip()
        end

        if noclipActive then
            for part in pairs(noclipParts) do
                if part and part.Parent and part.CanCollide then
                    part.CanCollide = false
                end
            end
        end
    end)

    local characterAddedConnection = LocalPlayer.CharacterAdded:Connect(function(character)
        DestroyPlatform()
        RemoveLegacySupport(character)
    end)

    local characterRemovingConnection = LocalPlayer.CharacterRemoving:Connect(function(character)
        if platformCharacter == character then
            DestroyPlatform()
        end
        if noclipCharacter == character then
            RestoreNoclip()
        end
    end)

    local Controller = {}

    function Controller:Destroy()
        if destroyed then return false end
        destroyed = true
        DestroyPlatform()
        RestoreNoclip()
        return true
    end

    KeepConnection(waterConnection)
    KeepConnection(noclipConnection)
    KeepConnection(characterAddedConnection)
    KeepConnection(characterRemovingConnection)
    RegisterCleanup(function()
        Controller:Destroy()
    end)

    return Controller
end
