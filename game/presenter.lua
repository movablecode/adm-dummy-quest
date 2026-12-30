-- game/presenter.lua — Single-opts-table presenter callback slot implementation for ADQ.
-- Matches ADM-design CallbackSlots contract: function(opts).

local M = {}

function M.new()
  local p = {
    contract = "opts",
    active_say = nil,
    hover = nil,
  }

  function p.say(opts)
    opts = opts or {}
    p.active_say = {
      speaker = opts.speaker or "narrator",
      speaker_name = opts.speaker_name or tostring(opts.speaker or ""),
      text = opts.text or "",
      style = opts.style or "bubble",
      speaker_pos = opts.speaker_pos,
    }
    if pyro and pyro.debug_output and pyro.debug_output.log then
      pcall(pyro.debug_output.log, "info", string.format("[adq:%s] %s: %s", p.active_say.style, p.active_say.speaker_name, p.active_say.text))
    end
  end

  function p.clear_say(_opts)
    p.active_say = nil
  end

  function p.cursor(opts)
    p.hover = opts
  end

  function p.draw(g, W, H)
    local s = p.active_say
    if not s then return end
    if s.style == "bubble" and s.speaker_pos then
      local bw = math.min(W - 24, math.max(160, #s.text * 8 + 20))
      local bx = math.max(12, math.min(W - bw - 12, math.floor(s.speaker_pos.x - bw / 2)))
      local by = math.max(40, math.floor(s.speaker_pos.y - 96))
      g.fill(bx, by, bw, 30, "#101320")
      g.rect(bx, by, bw, 30, "#FFD166")
      g.text(bx + 8, by + 10, s.speaker_name .. ": " .. s.text, "#FFFFFF", { scale = 1 })
    else
      local by = H - 68
      g.fill(20, by, W - 40, 56, "#101320")
      g.rect(20, by, W - 40, 56, "#E9C46A")
      g.text(32, by + 10, s.speaker_name, "#E9C46A", { scale = 1 })
      g.text(32, by + 28, s.text, "#FFFFFF", { scale = 1 })
      g.text(W - 128, by + 38, "[CLICK/SPACE]", "#90A4AE", { scale = 1 })
    end
  end

  return p
end

return M
