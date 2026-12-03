local keycodes = require("engine.keycodes")
local timer = require("engine.timer")

local M = {}

local log = hs.logger.new("clipboard", "warning")

local POLL = 0.2
local RESTORE_DELAY = 0.3

local config = nil
local history = {}
local lastChange = nil
local watcher = nil
local lease = nil

local PRIVATE_TYPES = {
    ["org.nspasteboard.ConcealedType"] = true,
    ["org.nspasteboard.TransientType"] = true,
}

local function isPrivate()
    for _, uti in ipairs(hs.pasteboard.contentTypes() or {}) do
        if PRIVATE_TYPES[uti] then return true end
    end
    return false
end

local function snapshot()
    if isPrivate() then return nil end
    local img = hs.pasteboard.readImage()
    if img then return { kind = "image", data = img } end
    local str = hs.pasteboard.readString()
    if str and str ~= "" then return { kind = "text", data = str } end
    return nil
end

local function record()
    local item = snapshot()
    if not item then return end
    table.insert(history, 1, item)
    while #history > config.size do
        table.remove(history)
    end
end

local function pasteIndex(n)
    local item = history[n]
    if not item then
        hs.alert.show("Clipboard history: empty slot " .. n)
        return
    end
    if item.kind == "image" then
        hs.pasteboard.writeObjects(item.data)
    else
        hs.pasteboard.setContents(item.data)
    end
    lastChange = hs.pasteboard.changeCount()
    hs.eventtap.keyStroke({ "cmd" }, keycodes.US_ANSI.v)
end

function M.pasteAt(n)
    return function()
        pasteIndex(n)
    end
end

local function suspend()
    if watcher then watcher:stop() end
end

local function resume()
    lastChange = hs.pasteboard.changeCount()
    if watcher then watcher:start() end
end

local function restore(saved)
    if next(saved) then
        hs.pasteboard.writeAllData(saved)
    else
        hs.pasteboard.clearContents()
    end
end

function M.borrow()
    if lease then return nil end
    local saved, count = hs.pasteboard.readAllData() or {}, hs.pasteboard.changeCount()
    suspend()
    local borrowed = {}
    lease = borrowed

    function borrowed.paste(text, done)
        hs.pasteboard.setContents(text)
        pcall(hs.eventtap.keyStroke, { "cmd" }, keycodes.US_ANSI.v, 0)
        timer.after(RESTORE_DELAY, done)
    end

    function borrowed.giveBack()
        if lease ~= borrowed then return end
        lease = nil
        if hs.pasteboard.changeCount() ~= count then
            local ok, err = pcall(restore, saved)
            if not ok then log.e(err) end
        end
        resume()
    end

    return borrowed
end

function M.pasteTransformed(transform)
    return function()
        local borrowed = M.borrow()
        if not borrowed then return end
        local ok, err = xpcall(function()
            local text = hs.pasteboard.readString()
            if not text or text == "" then return borrowed.giveBack() end
            borrowed.paste(transform(text), borrowed.giveBack)
        end, debug.traceback)
        if not ok then
            log.e(err)
            borrowed.giveBack()
        end
    end
end

function M.start(settings)
    config = settings
    lastChange = hs.pasteboard.changeCount()
    record()
    watcher = hs.timer.new(POLL, function()
        local cc = hs.pasteboard.changeCount()
        if cc == lastChange then return end
        lastChange = cc
        record()
    end)
    watcher:start()
    return M
end

return M
