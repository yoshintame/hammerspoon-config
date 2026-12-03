local format = require("features.quote-reply.format")

local function block(body)
    return "<quote>\n" .. body .. "\n</quote>\n"
end

local function inline(body)
    return "\u{AB}" .. body .. "\u{BB}\n"
end

describe("normalize", function()
    it("turns CRLF and CR into LF", function()
        assert.are.equal("a\nb\nc", format.normalize("a\r\nb\rc"))
    end)

    it("turns line and paragraph separators into LF", function()
        assert.are.equal("a\nb\nc", format.normalize("a\u{2028}b\u{2029}c"))
    end)

    it("turns NBSP into a space", function()
        assert.are.equal("a b", format.normalize("a\u{A0}b"))
    end)

    it("drops zero-width characters", function()
        assert.are.equal("ab", format.normalize("\u{200B}a\u{200C}\u{200D}b\u{2060}\u{FEFF}"))
    end)
end)

describe("quote", function()
    it("keeps a short single line inline", function()
        assert.are.equal(inline("hello"), format.quote("hello"))
    end)

    it("normalizes before quoting", function()
        assert.are.equal(inline("a b"), format.quote("a\u{A0}\u{200B}b"))
        assert.are.equal(block("a\nb"), format.quote("a\r\nb"))
        assert.are.equal(block("a\nb"), format.quote("a\rb"))
        assert.are.equal(block("a\nb\nc"), format.quote("a\u{2028}b\u{2029}c"))
    end)

    it("drops leading blank lines and keeps the indentation of the first line", function()
        assert.are.equal(inline("hello"), format.quote("\n \n\t\nhello"))
        assert.are.equal(block("  indented\nline"), format.quote("\n\n  indented\nline"))
    end)

    it("trims leading spaces of an inline quote", function()
        assert.are.equal(inline("hi"), format.quote("   hi"))
    end)

    it("drops trailing whitespace", function()
        assert.are.equal(inline("hello"), format.quote("hello  \n\t\n"))
        assert.are.equal(block("a\nb"), format.quote("a\nb \n\n"))
    end)

    it("keeps up to 80 characters inline", function()
        assert.are.equal(80, format.INLINE_QUOTE_MAX)
        assert.are.equal(inline(("a"):rep(80)), format.quote(("a"):rep(80)))
        assert.are.equal(block(("a"):rep(81)), format.quote(("a"):rep(81)))
    end)

    it("counts UTF-8 characters, not bytes", function()
        assert.are.equal(inline(("я"):rep(80)), format.quote(("я"):rep(80)))
        assert.are.equal(block(("я"):rep(81)), format.quote(("я"):rep(81)))
    end)

    it("puts multiple lines into a quote block", function()
        assert.are.equal(block("first\n\nsecond"), format.quote("first\n\nsecond"))
    end)

    it("returns nil for empty or invisible text", function()
        assert.is_nil(format.quote(""))
        assert.is_nil(format.quote("  \n\t"))
        assert.is_nil(format.quote("\u{200B}"))
        assert.is_nil(format.quote("\u{A0}"))
        assert.is_nil(format.quote("\u{FEFF}\u{A0}\r\n\u{2028}"))
    end)
end)

describe("separator", function()
    it("starts a new line when the input is unreadable", function()
        assert.are.equal("\n", format.separator(nil))
    end)

    it("adds nothing to an empty input", function()
        assert.are.equal("", format.separator(""))
        assert.are.equal("", format.separator("\n"))
        assert.are.equal("", format.separator(" \u{A0}\u{200B}"))
    end)

    it("adds nothing after a blank line", function()
        assert.are.equal("", format.separator("text\n\n"))
        assert.are.equal("", format.separator("text\r\n\r\n"))
    end)

    it("adds one newline after a line break", function()
        assert.are.equal("\n", format.separator("text\n"))
        assert.are.equal("\n", format.separator("text\r\n"))
    end)

    it("adds a blank line after text", function()
        assert.are.equal("\n\n", format.separator("text"))
    end)
end)
