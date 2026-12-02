local chord = require("engine.chord")

local M = {}

function M.shortcut(keystroke, delay)
    local mods, key = chord.hotkey(keystroke)
    return function()
        hs.eventtap.keyStroke(mods, key, delay)
    end
end

function M.codeBlock(text)
    local newline = text:sub(-1) == "\n" and "" or "\n"
    return "```\n" .. text .. newline .. "```"
end

local INLINE_QUOTE_MAX = 80

local INVISIBLE = { "\u{200B}", "\u{200C}", "\u{200D}", "\u{2060}", "\u{FEFF}" }

function M.normalize(text)
    local out = text:gsub("\r\n?", "\n"):gsub("\u{2028}", "\n"):gsub("\u{2029}", "\n"):gsub("\u{A0}", " ")
    for _, char in ipairs(INVISIBLE) do
        out = out:gsub(char, "")
    end
    return out
end

function M.quote(text)
    local body = M.normalize(text):gsub("^%s*\n", ""):gsub("%s+$", "")
    local inline = body:gsub("^%s+", "")
    if not body:find("\n", 1, true) and (utf8.len(inline) or #inline) <= INLINE_QUOTE_MAX then
        return "\u{AB}" .. inline .. "\u{BB}\n"
    end
    return "<quote>\n" .. body .. "\n</quote>\n"
end

function M.text(s)
    return function()
        local out = s
        if type(s) == "function" then out = s() end
        if out == nil then out = "" end
        hs.eventtap.keyStrokes(tostring(out))
    end
end

function M.date(fmt)
    return M.text(function()
        return (os.date(fmt):gsub("^%s+", ""))
    end)
end

function M.unixTime()
    return M.text(function()
        return tostring(os.time())
    end)
end

return M
