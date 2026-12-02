local chord = require("engine.chord")
local clipboard = require("features.clipboard-history")
local input = require("actions.input")
local selection = require("features.selection")
local timer = require("engine.timer")

local M = {}

local TEXT_ROLES = {
    AXTextArea = true,
    AXTextField = true,
}

local config = nil

local function press(keystroke)
    local mods, key = chord.hotkey(keystroke)
    hs.eventtap.keyStroke(mods, key, 0)
end

local function inputValue(app)
    local ok, value = pcall(function()
        local element = hs.axuielement.applicationElement(app):attributeValue("AXFocusedUIElement")
        if not element or not TEXT_ROLES[element:attributeValue("AXRole")] then return nil end
        return element:attributeValue("AXValue")
    end)
    if ok and type(value) == "string" then return value end
    return nil
end

local function separator(value)
    if value == nil then return "\n" end
    if value == "" or value:sub(-1) == "\n" then return "" end
    return "\n"
end

local function quoteInto(app, focus)
    return selection.withCopied(function(text, release)
        press(focus)
        timer.after(config.focusSettleSeconds, function()
            press(config.keys.textEnd)
            clipboard.pasteText(separator(inputValue(app)) .. input.fence(text), release)
        end)
    end, config.tapCopyTimeout)
end

function M.trigger()
    if not config then return end
    local app = hs.application.frontmostApplication()
    local focus = app and config.focusInput[app:bundleID()]
    if focus then quoteInto(app, focus)() end
end

function M.start(settings)
    config = settings
    return M
end

return M
