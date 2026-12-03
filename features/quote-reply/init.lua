local format = require("features.quote-reply.format")
local input = require("actions.input")
local selection = require("features.selection")
local timer = require("engine.timer")

local M = {}

local log = hs.logger.new("quote-reply", "warning")

local FOCUS_POLL = 0.02

local config = nil
local apps = nil
local run = nil

local function focusedText(app)
    local ok, element = pcall(function()
        local focused = hs.axuielement.applicationElement(app):attributeValue("AXFocusedUIElement")
        if focused and selection.TEXT_ROLES[focused:attributeValue("AXRole")] then return focused end
        return nil
    end)
    return ok and element or nil
end

local function inputValue(app)
    local element = focusedText(app)
    if not element then return nil end
    local ok, value, placeholder = pcall(function()
        return element:attributeValue("AXValue"), element:attributeValue("AXPlaceholderValue")
    end)
    if not ok or type(value) ~= "string" then return nil end
    if value == placeholder then return "" end
    return value
end

local function frontmost(app)
    local front = hs.application.frontmostApplication()
    return front ~= nil and front:bundleID() == app:bundleID()
end

local function quote(s, text, keys)
    log.df("copied %q", text)
    local quoted = format.quote(text)
    if not quoted then return s.finish() end
    local app = s.app
    if not frontmost(app) then
        log.d("frontmost app changed, giving up")
        return s.finish()
    end
    keys.focus()
    local deadline = timer.now() + config.focusTimeout
    s.waitUntil(function()
        return focusedText(app) ~= nil or timer.now() > deadline
    end, function()
        if not focusedText(app) then
            log.d("input did not take focus, giving up")
            return s.finish()
        end
        keys.textEnd()
        local value = inputValue(app)
        log.df("input %q", value)
        local payload = format.separator(value) .. quoted
        log.df("payload %q", payload)
        s.borrow().paste(payload, s.finish)
    end, FOCUS_POLL)
end

function M.trigger()
    if not run then return end
    local app = hs.application.frontmostApplication()
    local keys = app and apps[app:bundleID()]
    if keys then run(keys) end
end

function M.start(settings)
    config = settings
    apps = {}
    for bundleID, keys in pairs(config.apps) do
        apps[bundleID] = {
            focus = input.shortcut(keys.focus, 0),
            textEnd = input.shortcut(keys.textEnd, 0),
        }
    end
    run = selection.withCopied(quote, { firstTimeout = config.firstCopyTimeout })
    return M
end

return M
