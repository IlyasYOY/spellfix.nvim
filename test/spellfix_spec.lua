local t = require "test.setup"
local spellfix = require "spellfix"

local case_number = 0

local function fail(message)
    error(message, 2)
end

local function contains(haystack, needle)
    t.matches(needle, tostring(haystack), true)
end

local function repo_root(path)
    local source = debug.getinfo(1, "S").source:sub(2)
    local root = vim.fn.fnamemodify(source, ":p:h:h")
    if not path then
        return root
    end
    return vim.fs.joinpath(root, path)
end

local function wait_for(predicate, message)
    local finished, reason = vim.wait(2000, predicate, 10)
    t.eq(true, finished, (message or "timed out") .. ": " .. tostring(reason))
end

local function find_choice(choices, kind, value)
    for _, choice in ipairs(choices) do
        if choice.kind == kind and (value == nil or choice.value == value) then
            return choice
        end
    end
    fail("choice not found: " .. kind .. " " .. tostring(value))
end

local function with_buffer(lines, run)
    case_number = case_number + 1
    local original_select = vim.ui.select
    local original_input = vim.ui.input
    local original_notify = vim.notify
    local original_win = vim.api.nvim_get_current_win()
    local original_buf = vim.api.nvim_get_current_buf()
    local original_spelllang = vim.o.spelllang
    local original_spellfile = vim.o.spellfile
    local work = vim.env.SPELLFIX_TEST_WORK or repo_root ".test-work"
    local test_dir = vim.fs.joinpath(work, "case-" .. case_number)
    local spellfile = vim.fs.joinpath(test_dir, "spell", "custom.utf-8.add")

    vim.fn.delete(test_dir, "rf")
    vim.fn.mkdir(vim.fs.dirname(spellfile), "p")

    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_win_set_buf(original_win, buf)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].filetype = "text"
    vim.bo[buf].modifiable = true
    vim.wo[original_win].spell = false
    vim.bo[buf].spelllang = "en_us"
    vim.bo[buf].spellfile = spellfile

    local notifications = {}
    vim.notify = function(message, level)
        notifications[#notifications + 1] = {
            message = tostring(message),
            level = level,
        }
    end
    spellfix.setup()

    local ok, err = xpcall(function()
        run {
            buf = buf,
            win = original_win,
            notifications = notifications,
            spellfile = spellfile,
        }
    end, debug.traceback)

    vim.ui.select = original_select
    vim.ui.input = original_input
    vim.notify = original_notify
    vim.o.spelllang = original_spelllang
    vim.o.spellfile = original_spellfile
    pcall(vim.cmd, "syntax clear")
    if vim.api.nvim_buf_is_valid(original_buf) then
        vim.api.nvim_win_set_buf(original_win, original_buf)
    end
    if vim.api.nvim_buf_is_valid(buf) then
        vim.api.nvim_buf_delete(buf, { force = true })
    end
    vim.fn.delete(test_dir, "rf")

    if not ok then
        error(err, 0)
    end
end

local function final_notification(context)
    return context.notifications[#context.notifications]
end

t.it("registers the public command", function()
    t.eq(2, vim.fn.exists ":SpellFix")
end)

t.it("validates configuration", function()
    local ok, err = pcall(spellfix.setup, { suggestion_count = 0 })
    t.eq(false, ok)
    contains(err, "positive integer")

    ok, err = pcall(spellfix.setup, { unknown = true })
    t.eq(false, ok)
    contains(err, "unknown setup option")
    spellfix.setup()
end)

t.it("replaces a suggestion through the command", function()
    with_buffer({ "The quik brown fox" }, function(context)
        vim.ui.select = function(choices, _, callback)
            callback(find_choice(choices, "replace", "quick"))
        end

        vim.cmd "SpellFix"
        wait_for(function()
            return #context.notifications > 0
        end)

        t.eq(
            "The quick brown fox",
            vim.api.nvim_buf_get_lines(context.buf, 0, 1, false)[1]
        )
        contains(final_notification(context).message, "fixed 1")
        t.eq(false, vim.wo[context.win].spell)
    end)
end)

t.it("honors an explicit command range", function()
    with_buffer({ "quik", "mispeling" }, function(context)
        local prompts = 0
        vim.ui.select = function(choices, _, callback)
            prompts = prompts + 1
            callback(find_choice(choices, "skip_once"))
        end

        vim.cmd "1SpellFix"
        wait_for(function()
            return #context.notifications > 0
        end)

        t.eq(1, prompts)
        contains(final_notification(context).message, "skipped 1")
    end)
end)

t.it("supports manual replacement after a multibyte prefix", function()
    with_buffer({ "🙂 quik" }, function(context)
        vim.ui.select = function(choices, _, callback)
            callback(find_choice(choices, "manual"))
        end
        vim.ui.input = function(_, callback)
            callback "quick"
        end

        vim.cmd "SpellFix"
        wait_for(function()
            return #context.notifications > 0
        end)

        t.eq(
            "🙂 quick",
            vim.api.nvim_buf_get_lines(context.buf, 0, 1, false)[1]
        )
    end)
end)

t.it("returns to the picker when manual input is cancelled", function()
    with_buffer({ "quik" }, function(context)
        local prompts = 0
        vim.ui.select = function(choices, _, callback)
            prompts = prompts + 1
            if prompts == 1 then
                callback(find_choice(choices, "manual"))
            else
                callback(find_choice(choices, "stop"))
            end
        end
        vim.ui.input = function(_, callback)
            callback(nil)
        end

        vim.cmd "SpellFix"
        wait_for(function()
            return #context.notifications > 0
        end)

        t.eq(2, prompts)
        contains(final_notification(context).message, "stopped")
    end)
end)

t.it("distinguishes skip once from skip all", function()
    with_buffer({ "quik quik quik" }, function(context)
        local prompts = 0
        vim.ui.select = function(choices, _, callback)
            prompts = prompts + 1
            if prompts == 1 then
                callback(find_choice(choices, "skip_once"))
            else
                callback(find_choice(choices, "skip_all"))
            end
        end

        vim.cmd "SpellFix"
        wait_for(function()
            return #context.notifications > 0
        end)

        t.eq(2, prompts)
        contains(final_notification(context).message, "skipped 3")
    end)
end)

t.it("adds a word to the persistent spellfile", function()
    with_buffer({ "blorptastic blorptastic" }, function(context)
        local prompts = 0
        vim.ui.select = function(choices, _, callback)
            prompts = prompts + 1
            callback(find_choice(choices, "add"))
        end

        vim.cmd "SpellFix"
        wait_for(function()
            return #context.notifications > 0
        end)

        t.eq(1, prompts)
        t.ok(vim.fn.filereadable(context.spellfile) == 1)
        contains(
            table.concat(vim.fn.readfile(context.spellfile), "\n"),
            "blorptastic"
        )
        contains(final_notification(context).message, "added 1")
    end)
end)

t.it("ignores syntax regions excluded from spell checking", function()
    with_buffer({ "A quik `mispeling`" }, function(context)
        vim.bo[context.buf].filetype = "markdown"
        vim.bo[context.buf].syntax = "markdown"

        local words = {}
        vim.ui.select = function(choices, opts, callback)
            words[#words + 1] = opts.prompt
            callback(find_choice(choices, "skip_once"))
        end

        vim.cmd "SpellFix"
        wait_for(function()
            return #context.notifications > 0
        end)

        t.eq(1, #words)
        contains(words[1], "quik")
    end)
end)

t.it("does not apply a stale picker result", function()
    with_buffer({ "quik" }, function(context)
        local pending
        local choices
        vim.ui.select = function(items, _, callback)
            choices = items
            pending = callback
        end

        vim.cmd "SpellFix"
        wait_for(function()
            return pending ~= nil
        end)
        vim.api.nvim_buf_set_lines(context.buf, 0, 1, false, { "changed" })
        pending(find_choice(choices, "replace", "quick"))
        wait_for(function()
            return #context.notifications > 0
        end)

        t.eq("changed", vim.api.nvim_buf_get_lines(context.buf, 0, 1, false)[1])
        contains(final_notification(context).message, "buffer changed")
    end)
end)

t.it("rejects duplicate sessions and unmodifiable buffers", function()
    with_buffer({ "quik" }, function(context)
        local pending
        local choices
        vim.ui.select = function(items, _, callback)
            choices = items
            pending = callback
        end

        local started = spellfix.review()
        t.ok(started)
        local err
        started, err = spellfix.review()
        t.eq(false, started)
        contains(err, "already active")

        pending(find_choice(choices, "stop"))
        wait_for(function()
            return #context.notifications > 0
        end)

        vim.bo[context.buf].modifiable = false
        started, err = spellfix.review()
        t.eq(false, started)
        contains(err, "not modifiable")
        vim.bo[context.buf].modifiable = true
    end)
end)

t.it("restores the original cursor when no errors exist", function()
    with_buffer(
        { "The quick brown fox", "Another correct line" },
        function(context)
            vim.api.nvim_win_set_cursor(context.win, { 1, 4 })
            vim.cmd "SpellFix"
            wait_for(function()
                return #context.notifications > 0
            end)

            t.eq(1, vim.api.nvim_win_get_cursor(context.win)[1])
            t.eq(4, vim.api.nvim_win_get_cursor(context.win)[2])
            contains(final_notification(context).message, "no spelling errors")
        end
    )
end)
