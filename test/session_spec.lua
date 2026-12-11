local t = require "test.setup"
local Session = require "spellfix.session"

t.describe("spellfix.session", function()
    local bufnr
    local winid
    local original_buf
    local original_notify

    t.before_each(function()
        winid = vim.api.nvim_get_current_win()
        original_buf = vim.api.nvim_win_get_buf(winid)
        original_notify = vim.notify
        vim.notify = function() end
        bufnr = vim.api.nvim_create_buf(false, true)
        vim.api.nvim_win_set_buf(winid, bufnr)
        vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "text" })
        vim.api.nvim_win_set_cursor(winid, { 1, 2 })
        vim.wo[winid].spell = false
    end)

    t.after_each(function()
        vim.notify = original_notify
        if vim.api.nvim_buf_is_valid(original_buf) then
            vim.api.nvim_win_set_buf(winid, original_buf)
        end
        if vim.api.nvim_buf_is_valid(bufnr) then
            vim.api.nvim_buf_delete(bufnr, { force = true })
        end
    end)

    t.it("restores state and finishes once", function()
        local finished = 0
        local session = Session.new {
            winid = winid,
            bufnr = bufnr,
            line1 = 1,
            line2 = 1,
            suggestion_count = 5,
            on_finish = function()
                finished = finished + 1
            end,
        }

        vim.wo[winid].spell = true
        vim.api.nvim_win_set_cursor(winid, { 1, 0 })
        session:finish "done"
        session:finish "done again"

        t.eq(1, finished)
        t.eq(false, vim.wo[winid].spell)
        t.eq({ 1, 2 }, vim.api.nvim_win_get_cursor(winid))
    end)

    t.it("tracks byte-oriented scan advancement", function()
        local session = Session.new {
            winid = winid,
            bufnr = bufnr,
            line1 = 1,
            line2 = 1,
            suggestion_count = 5,
            on_finish = function() end,
        }
        session:advance(1, 3, "word")
        t.eq(1, session.line)
        t.eq(7, session.col)
    end)
end)
