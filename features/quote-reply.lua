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

local function debug(label, value)
    if config.debug then print(("quote-reply: %s %q"):format(label, tostring(value))) end
end

local function press(keystroke)
    local mods, key = chord.hotkey(keystroke)
    hs.eventtap.keyStroke(mods, key, 0)
end

local function inputValue(app)
    local ok, value, placeholder = pcall(function()
        local element = hs.axuielement.applicationElement(app):attributeValue("AXFocusedUIElement")
        if not element or not TEXT_ROLES[element:attributeValue("AXRole")] then return nil end
        return element:attributeValue("AXValue"), element:attributeValue("AXPlaceholderValue")
    end)
    if not ok or type(value) ~= "string" then return nil end
    if value == placeholder then return "" end
    return value
end

local function separator(value)
    if value == nil then return "\n" end
    local normalized = input.normalize(value)
    if not normalized:match("%S") or normalized:sub(-2) == "\n\n" then return "" end
    if normalized:sub(-1) == "\n" then return "\n" end
    return "\n\n"
end

local function quoteInto(app, focus)
    return selection.withCopied(function(text, release)
        debug("copied", text)
        press(focus)
        timer.after(config.focusSettleSeconds, function()
            press(config.keys.textEnd)
            local value = inputValue(app)
            debug("input", value)
            local payload = separator(value) .. input.quote(text)
            debug("payload", payload)
            clipboard.pasteText(payload, release)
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
