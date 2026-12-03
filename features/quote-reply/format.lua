local M = {}

M.INLINE_QUOTE_MAX = 80

local INVISIBLE = { "\u{200B}", "\u{200C}", "\u{200D}", "\u{2060}", "\u{FEFF}" }

function M.normalize(text)
    local out = text:gsub("\r\n?", "\n"):gsub("\u{2028}", "\n"):gsub("\u{2029}", "\n"):gsub("\u{A0}", " ")
    for _, char in ipairs(INVISIBLE) do
        out = out:gsub(char, "")
    end
    return out
end

function M.separator(value)
    if value == nil then return "\n" end
    local normalized = M.normalize(value)
    if not normalized:match("%S") or normalized:sub(-2) == "\n\n" then return "" end
    if normalized:sub(-1) == "\n" then return "\n" end
    return "\n\n"
end

function M.quote(text)
    local body = M.normalize(text):gsub("^%s*\n", ""):gsub("%s+$", "")
    if body == "" then return nil end
    local inline = body:gsub("^%s+", "")
    if not body:find("\n", 1, true) and (utf8.len(inline) or #inline) <= M.INLINE_QUOTE_MAX then
        return "\u{AB}" .. inline .. "\u{BB}\n"
    end
    return "<quote>\n" .. body .. "\n</quote>\n"
end

return M
