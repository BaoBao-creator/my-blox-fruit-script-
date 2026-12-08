-- Blox Fruits | Shared Tool Equipment and Native Activation
-- Tool:Activate() raises the normal Tool.Activated signal, equivalent to using
-- the equipped tool's normal activation path rather than FastAttack remotes.

return function(Context)
    local LocalPlayer = Context.LocalPlayer

    local function GetToolCategory(Tool)
        if not Tool or not Tool:IsA("Tool") then
            return nil
        end

        local Tooltip = ""
        pcall(function()
            Tooltip = Tool.ToolTip
        end)

        Tooltip = string.lower(tostring(Tooltip or ""))

        if Tooltip == "melee" or Tooltip == "sword" or Tooltip == "gun" then
            return string.upper(string.sub(Tooltip, 1, 1)) .. string.sub(Tooltip, 2)
        end

        if Tooltip == "blox fruit" or Tooltip == "demon fruit" then
            return "Blox Fruit"
        end

        if Tooltip == "" and string.lower(Tool.Name) == "combat" then
            return "Melee"
        end

        return nil
    end

    local function FindTool(Category)
        local Character = LocalPlayer.Character
        local Backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
            or LocalPlayer:FindFirstChild("Backpack")

        if not Character or not Backpack then
            return nil
        end

        -- Prefer the already-equipped matching tool.
        for _, Tool in ipairs(Character:GetChildren()) do
            if Tool:IsA("Tool") and GetToolCategory(Tool) == Category then
                return Tool
            end
        end

        for _, Tool in ipairs(Backpack:GetChildren()) do
            if Tool:IsA("Tool") and GetToolCategory(Tool) == Category then
                return Tool
            end
        end

        return nil
    end

    local function Equip(Category)
        local Character = LocalPlayer.Character
        local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
        local Tool = FindTool(Category)

        if not Character or not Humanoid or not Tool then
            return nil
        end

        if Tool.Parent ~= Character then
            local Success = pcall(function()
                Humanoid:EquipTool(Tool)
            end)

            if not Success or Tool.Parent ~= Character then
                return nil
            end
        end

        return Tool
    end

    local function Activate(Tool)
        local Character = LocalPlayer.Character
        if not Tool or not Tool:IsA("Tool") or Tool.Parent ~= Character then
            return false, "Tool is not equipped"
        end

        local Success, ErrorMessage = pcall(function()
            Tool:Activate()
            task.wait(0.05)
            Tool:Deactivate()
        end)

        if not Success then
            return false, tostring(ErrorMessage)
        end

        return true
    end

    return {
        GetToolCategory = GetToolCategory,
        FindTool = FindTool,
        Equip = Equip,
        Activate = Activate,
    }
end
