-- Public entry point for the UI framework.
-- The loader initializes UITheme, all components, UISection, UITab, and UIWindow before this module.

return function(Context)
    assert(type(Context) == "table", "UI requires a shared Context.")

    local WindowModule = assert(Context.UIWindow, "UIWindow must be initialized before UI.")
    local Theme = assert(Context.UITheme, "UITheme must be initialized before UI.")

    local Environment = Context.Env
    if type(Environment) ~= "table" then
        Environment = _G
    end

    local UI = {}
    UI.__index = UI

    local function DestroyWindow(window)
        if type(window) == "table" and type(window.Destroy) == "function" then
            pcall(function()
                window:Destroy()
            end)
        end
    end

    function UI:CreateWindow(options)
        local windowOptions = {}
        if options ~= nil then
            assert(type(options) == "table", "CreateWindow expects an options table.")
            for key, value in pairs(options) do
                windowOptions[key] = value
            end
        end

        windowOptions.Theme = windowOptions.Theme or Theme

        local previousWindow = Environment.MyBloxFruitScriptUIWindow
        DestroyWindow(previousWindow)

        if self._Window and self._Window ~= previousWindow then
            DestroyWindow(self._Window)
        end

        self._Window = nil
        Environment.MyBloxFruitScriptUIWindow = nil

        local window = WindowModule.new(windowOptions)
        self._Window = window
        Environment.MyBloxFruitScriptUIWindow = window

        return window
    end

    function UI:Destroy()
        local window = self._Window or Environment.MyBloxFruitScriptUIWindow
        DestroyWindow(window)

        if Environment.MyBloxFruitScriptUIWindow == window then
            Environment.MyBloxFruitScriptUIWindow = nil
        end

        self._Window = nil
    end

    return setmetatable({}, UI)
end
