local t = require "test.setup"
local spellfix = require "spellfix"

t.describe("spellfix API", function()
    t.it("validates review options without starting a session", function()
        local started, err = spellfix.review "invalid"
        t.eq(false, started)
        t.matches("must be a table", err, true)

        started, err = spellfix.review { unknown = true }
        t.eq(false, started)
        t.matches("unknown review option", err, true)

        started, err = spellfix.review { line1 = 0 }
        t.eq(false, started)
        t.matches("line1 is outside", err, true)
    end)
end)
