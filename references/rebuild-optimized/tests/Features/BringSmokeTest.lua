-- Manual Roblox executor test: no destination means no Bring.
local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/Bring.lua"
local chunk, compileError = loadstring(game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock())))
assert(chunk, compileError)
local factory = chunk()

local enemies = Instance.new("Folder")
enemies.Name = "BringSmokeTestEnemies"
enemies.Parent = workspace

local function MakeNPC(name, position, walkSpeed)
    local model = Instance.new("Model")
    model.Name = name
    local root = Instance.new("Part")
    root.Name = "HumanoidRootPart"
    root.Size = Vector3.new(2, 2, 1)
    root.Anchored = false
    root.CanCollide = true
    root.CFrame = CFrame.new(position)
    root.Parent = model
    model.PrimaryPart = root
    local bodyPart = Instance.new("Part")
    bodyPart.Name = "Torso"
    bodyPart.Size = Vector3.new(2, 2, 1)
    bodyPart.Anchored = false
    bodyPart.CanCollide = true
    bodyPart.CFrame = CFrame.new(position + Vector3.new(0, 2, 0))
    bodyPart.Parent = model
    local humanoid = Instance.new("Humanoid")
    humanoid.WalkSpeed = walkSpeed or 16
    humanoid.Parent = model
    model.Parent = enemies
    return model, root, humanoid, bodyPart
end

local targetPosition = Vector3.new(1000, 5000, 1000)
local anchor, anchorRoot, anchorHumanoid, anchorBody = MakeNPC("Bandit", targetPosition, 17)
local bandit, banditRoot, banditHumanoid, banditBody =
    MakeNPC("Bandit", targetPosition + Vector3.new(80, 0, 0), 19)
local monkey, monkeyRoot, monkeyHumanoid, monkeyBody =
    MakeNPC("Monkey", targetPosition + Vector3.new(60, 0, 0), 18)
local _, outOfRangeRoot = MakeNPC("Bandit", targetPosition + Vector3.new(250, 0, 0), 16)
local _, unrelatedRoot = MakeNPC("Gorilla", targetPosition + Vector3.new(40, 0, 0), 16)

local hiddenPropertyCalls = {}
local settings = {
    Values = { BringEnabled = true, BringOnlySelectedMobs = true, LockMobEnabled = true },
    SetBringEnabled = function(self, value) self.Values.BringEnabled = value end,
    SetBringOnlySelectedMobs = function(self, value) self.Values.BringOnlySelectedMobs = value end,
    SetLockMobEnabled = function(self, value) self.Values.LockMobEnabled = value end,
}
local bring = factory({
    Enemies = enemies,
    Settings = settings,
    LocalPlayer = {},
    RunService = game:GetService("RunService"),
    Env = {
        sethiddenproperty = function(_, property, value) hiddenPropertyCalls[property] = value end,
    },
})

assert(bring:AddMobName("Bandit"), "Script should add a managed mob name.")
assert(bring:AddMobName("Monkey"), "Script should add multiple names.")
assert(not bring:AddMobName(" Bandit "), "Normalized duplicates should be ignored.")
task.wait(0.3)
assert(not hiddenPropertyCalls.SimulationRadius,
    "No SimulationRadius request should happen before a destination is set.")
assert(anchorRoot.CanCollide and banditRoot.CanCollide and monkeyRoot.CanCollide,
    "No NPC should be changed while BringPosition is nil.")
assert(not anchorRoot:FindFirstChild("BFSimpleBringForce")
    and not banditRoot:FindFirstChild("BFSimpleBringForce")
    and not monkeyRoot:FindFirstChild("BFSimpleBringForce"),
    "No physics mover should be created while BringPosition is nil.")

assert(bring:SetBringPosition(targetPosition), "BringPosition should accept a Vector3.")
task.wait(0.25)
assert(hiddenPropertyCalls.SimulationRadius and hiddenPropertyCalls.MaxSimulationRadius,
    "Bring should request SimulationRadius after a destination is supplied.")
assert(not anchorRoot.Anchored and not banditRoot.Anchored and not monkeyRoot.Anchored,
    "Bring and Lock Mob must never anchor NPC assemblies.")
assert(anchorHumanoid.WalkSpeed == 0, "An NPC already at BringPosition should be locked.")
assert(not anchorRoot.CanCollide and not anchorBody.CanCollide, "Managed NPC collision should be disabled.")
assert(not banditRoot.CanCollide and not banditBody.CanCollide, "Bandit should pass through walls.")
assert(not monkeyRoot.CanCollide and not monkeyBody.CanCollide, "Monkey should also be brought.")
assert(outOfRangeRoot.CanCollide and unrelatedRoot.CanCollide,
    "Out-of-range and unselected NPCs must stay untouched.")

local banditForce = banditRoot:FindFirstChild("BFSimpleBringForce")
local monkeyForce = monkeyRoot:FindFirstChild("BFSimpleBringForce")
assert(banditForce and banditForce:IsA("BodyPosition"), "Bandit should use a physics mover.")
assert(monkeyForce and monkeyForce:IsA("BodyPosition"), "Each brought NPC should use its own mover.")
local oldBanditTarget, oldMonkeyTarget = banditForce.Position, monkeyForce.Position
task.wait(0.12)
assert((banditForce.Position - oldBanditTarget).Magnitude > 0, "Bandit mover should advance.")
assert((monkeyForce.Position - oldMonkeyTarget).Magnitude > 0, "Monkey mover should advance.")

bring:SetOnlySelectedMobs(false)
task.wait(0.25)
assert(not unrelatedRoot.CanCollide and unrelatedRoot:FindFirstChild("BFSimpleBringForce"),
    "Selected-only OFF should include every eligible NPC in range.")

local nextPosition = targetPosition + Vector3.new(100, 0, 0)
assert(bring:SetBringPosition(nextPosition), "BringPosition should be replaceable.")
task.wait(0.25)
assert(anchorHumanoid.WalkSpeed == 17,
    "Changing BringPosition should release old locks while NPCs move.")
assert(anchorRoot:FindFirstChild("BFSimpleBringForce"),
    "A previously locked NPC should move toward the new destination.")

assert(bring:SetBringPosition(targetPosition), "Bring should accept another explicit destination.")
task.wait(0.25)
assert(anchorHumanoid.WalkSpeed == 0, "Lock Mob should lock the NPC again after it reaches the new destination.")

assert(bring:SetBringPosition(nil), "Passing nil should clear BringPosition and stop Bring.")
assert(anchorHumanoid.WalkSpeed == 17, "Clearing BringPosition should restore a locked NPC's original movement.")
assert(banditHumanoid.WalkSpeed == 19, "Clearing BringPosition should restore Bandit's movement.")
assert(monkeyHumanoid.WalkSpeed == 18, "Clearing BringPosition should restore Monkey's movement.")
task.wait(0.25)
assert(anchorRoot.CanCollide and anchorBody.CanCollide, "Clearing position should restore anchor collisions.")
assert(banditRoot.CanCollide and banditBody.CanCollide, "Clearing position should restore Bandit collisions.")
assert(monkeyRoot.CanCollide and monkeyBody.CanCollide, "Clearing position should restore Monkey collisions.")
assert(unrelatedRoot.CanCollide, "Clearing position should restore all managed NPCs.")
assert(not anchorRoot:FindFirstChild("BFSimpleBringForce")
    and not banditRoot:FindFirstChild("BFSimpleBringForce")
    and not monkeyRoot:FindFirstChild("BFSimpleBringForce"),
    "Clearing position should destroy all physics movers.")
task.wait(0.3)
assert(anchorRoot.CanCollide and banditRoot.CanCollide and monkeyRoot.CanCollide,
    "Bring must stay inactive while BringPosition is nil.")

bring:Destroy()
enemies:Destroy()
print("[BF Bring Test] No-position idle, explicit destination, filtering, Lock Mob and cleanup passed.")
