local t = require "test.setup"
local config = require "spellfix.config"

t.describe("spellfix.config", function()
    t.before_each(function()
        config.setup()
    end)

    t.after_each(function()
        config.setup()
    end)

    t.it("uses defaults and applies valid options", function()
        t.eq(5, config.suggestion_count())
        config.setup { suggestion_count = 12 }
        t.eq(12, config.suggestion_count())
        config.setup()
        t.eq(5, config.suggestion_count())
    end)

    t.it("rejects unknown and invalid options", function()
        t.matches(
            "unknown setup option",
            t.pcall_err(function()
                config.setup { unknown = true }
            end),
            true
        )
        t.matches(
            "positive integer",
            t.pcall_err(function()
                config.setup { suggestion_count = 0 }
            end),
            true
        )
        t.matches(
            "positive integer",
            t.pcall_err(function()
                config.setup { suggestion_count = 1.5 }
            end),
            true
        )
    end)
end)
