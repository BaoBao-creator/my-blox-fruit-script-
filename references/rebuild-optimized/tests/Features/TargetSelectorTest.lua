-- Manual pure-logic test for src/Features/TargetSelector.lua.
-- Run in the Roblox executor after updating the branch.

local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/Features/TargetSelector.lua"
local chunk, compileError = loadstring(game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock())))
assert(chunk, compileError)

local selectorFactory = chunk()
local selector = selectorFactory({})

local function Candidate(name, distance)
    return {
        Name = name,
        DistanceSquared = distance * distance,
    }
end

local nearestNormal = Candidate("Bandit", 5)
local fartherPriorityA = Candidate("Boss", 30)
local fartherPriorityB = Candidate("Elite", 20)

assert(selector.Select({ nearestNormal, fartherPriorityA, fartherPriorityB }, {
    "Boss",
    "Elite",
}) == fartherPriorityB, "Nearest priority target must win over a closer normal target.")

assert(selector.Select({ nearestNormal, fartherPriorityA }, {
    Boss = true,
}) == fartherPriorityA, "Name-keyed priority sets should also be supported.")

local runtimePriorities = { "Boss" }
assert(selector.Select({ nearestNormal, fartherPriorityA, fartherPriorityB }, runtimePriorities) == fartherPriorityA,
    "The initial script-owned priority list should be applied.")

table.insert(runtimePriorities, "Elite")
assert(selector.Select({ nearestNormal, fartherPriorityA, fartherPriorityB }, runtimePriorities) == fartherPriorityB,
    "Names appended by another feature at runtime should affect the next attack cycle.")

local nearestOther = Candidate("Monkey", 3)
assert(selector.Select({ nearestNormal, nearestOther }, {}) == nearestOther,
    "Without priority targets, the nearest target must win.")

assert(selector.Select({}, {}) == nil, "An empty candidate list must return nil.")
assert(selector.Select(nil, {}) == nil, "A missing candidate list must return nil.")

print("[FastAttack Test] Target priority and nearest-target selection passed.")
