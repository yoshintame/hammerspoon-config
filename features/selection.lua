local clipboard = require("features.clipboard-history")
local keycodes = require("engine.keycodes")
local timer = require("engine.timer")

local M = {}

local log = hs.logger.new("selection", "warning")

local COPY_POLL = 0.02
local COPY_TIMEOUT = 0.5
local SELECT_ALL_SETTLE = 0.05
local POINTER_SELECT_SETTLE = 0.05
local BUSY_TIMEOUT = 2
local POINTER_ANCESTORS = 3

M.TEXT_ROLES = {
    AXTextField = true,
    AXTextArea = true,
    AXComboBox = true,
    AXSearchField = true,
}

local POINTER_ROLES = { AXStaticText = true }
for role in pairs(M.TEXT_ROLES) do
    POINTER_ROLES[role] = true
end

local INTERACTIVE_ROLES = {
    AXButton = true,
    AXCheckBox = true,
    AXDisclosureTriangle = true,
    AXLink = true,
    AXMenuButton = true,
    AXMenuItem = true,
    AXPopUpButton = true,
    AXRadioButton = true,
}

local current = nil

local function newSession()
    local s = { started = timer.now(), app = hs.application.frontmostApplication() }

    function s.finish()
        if s.done then return end
        s.done = true
        if s.lease then s.lease.giveBack() end
        if current == s then current = nil end
    end

    function s.guard(fn)
        return function(...)
            if s.done then return end
            local ok, err = xpcall(fn, debug.traceback, ...)
            if not ok then
                log.e(err)
                s.finish()
            end
        end
    end

    function s.after(seconds, fn)
        return timer.after(seconds, s.guard(fn))
    end

    function s.waitUntil(predicate, fn, interval)
        return timer.waitUntil(function()
            if s.done then return true end
            local ok, result = pcall(predicate)
            if ok then return result end
            log.e(result)
            s.finish()
            return true
        end, s.guard(fn), interval)
    end

    function s.borrow()
        s.lease = s.lease or clipboard.borrow()
        return s.lease
    end

    return s
end

local function begin()
    if current then
        if timer.now() - current.started < BUSY_TIMEOUT then return nil end
        current.finish()
    end
    current = newSession()
    return current
end

local function exclusive(start)
    return function(...)
        local s = begin()
        if s then s.guard(start)(s, ...) end
    end
end

local function command(key)
    return pcall(hs.eventtap.keyStroke, { "cmd" }, keycodes.US_ANSI[key], 0)
end

local function present(text)
    if text and text:match("%S") then return text end
    return nil
end

local function accessibleSelection()
    local element = hs.uielement.focusedElement()
    if not element then return nil end
    local text = element:selectedText()
    if text and text ~= "" then return text end
    if text == "" and M.TEXT_ROLES[element:role()] then return "" end
    return nil
end

local function copySelection(s, timeout, done)
    if not s.borrow() then
        log.d("clipboard is borrowed, giving up")
        return s.finish()
    end
    local before = hs.pasteboard.changeCount()
    s.copiedFrom = before
    if not command("c") then return done(nil) end
    local deadline = timer.now() + (timeout or COPY_TIMEOUT)
    s.waitUntil(function()
        return hs.pasteboard.changeCount() ~= before or timer.now() > deadline
    end, function()
        done(hs.pasteboard.changeCount() ~= before and hs.pasteboard.readString() or nil)
    end, COPY_POLL)
end

local function lateCopy(s)
    if s.copiedFrom and hs.pasteboard.changeCount() ~= s.copiedFrom then return hs.pasteboard.readString() end
    return nil
end

local function readSelection(s, timeout, done)
    local ok, text = pcall(accessibleSelection)
    if ok and text ~= nil then return done(text) end
    copySelection(s, timeout, done)
end

local function selectAll(s, done)
    command("a")
    s.after(SELECT_ALL_SETTLE, function()
        done(true)
    end)
end

local function interactive(element)
    for _ = 0, POINTER_ANCESTORS do
        if not element then return false end
        if INTERACTIVE_ROLES[element:attributeValue("AXRole")] then return true end
        element = element:attributeValue("AXParent")
    end
    return false
end

local function textUnderPointer(s, point)
    if not s.app then return false end
    local ok, result = pcall(function()
        local element = hs.axuielement.systemElementAtPosition(point)
        if not element or element:pid() ~= s.app:pid() then return false end
        local role = element:attributeValue("AXRole")
        log.df("under pointer: %s", role)
        return POINTER_ROLES[role] == true and not interactive(element)
    end)
    return ok and result
end

local function selectAtPointer(s, done)
    local point = hs.mouse.absolutePosition()
    if not textUnderPointer(s, point) then return done(false) end
    local types = hs.eventtap.event.types
    local clickState = hs.eventtap.event.properties.mouseEventClickState
    for clicks = 1, 3 do
        for _, kind in ipairs({ types.leftMouseDown, types.leftMouseUp }) do
            hs.eventtap.event.newMouseEvent(kind, point):setProperty(clickState, clicks):post()
        end
    end
    s.after(POINTER_SELECT_SETTLE, function()
        done(true)
    end)
end

local function capture(s, options, done)
    options.read(s, options.firstTimeout, function(text)
        text = present(text) or present(lateCopy(s))
        if text then return done(text) end
        options.fallback(s, function(selected)
            if not selected or not options.reread then return done(nil) end
            options.read(s, nil, function(again)
                done(present(again))
            end)
        end)
    end)
end

local TEXT_CAPTURE = { read = readSelection, fallback = selectAll, reread = true }
local SELECTED_CAPTURE = { read = readSelection, fallback = selectAll, reread = false }

function M.withText(fn)
    return exclusive(function(s)
        capture(s, TEXT_CAPTURE, function(text)
            s.finish()
            if text then fn(text) end
        end)
    end)
end

function M.withSelected(fn)
    return exclusive(function(s)
        capture(s, SELECTED_CAPTURE, function()
            s.finish()
            fn()
        end)
    end)
end

function M.withCopied(fn, options)
    local copied = {
        read = copySelection,
        fallback = selectAtPointer,
        reread = true,
        firstTimeout = options and options.firstTimeout,
    }
    return exclusive(function(s, ...)
        local args = table.pack(...)
        capture(s, copied, function(text)
            if not text then return s.finish() end
            fn(s, text, table.unpack(args, 1, args.n))
        end)
    end)
end

return M
