-- game/pathfind.lua — Pure-Lua grid A* pathfinder over walk_area polygon minus obstacles.

local M = {}

function M.point_in_polygon(px, py, poly)
  if not poly or #poly < 3 then return true end
  local inside = false
  local j = #poly
  for i = 1, #poly do
    local xi, yi = poly[i][1], poly[i][2]
    local xj, yj = poly[j][1], poly[j][2]
    local denom = (yj - yi)
    if math.abs(denom) < 1e-9 then denom = 1e-9 end
    local intersect = ((yi > py) ~= (yj > py)) and (px < (xj - xi) * (py - yi) / denom + xi)
    if intersect then inside = not inside end
    j = i
  end
  return inside
end

function M.point_in_rect(px, py, r)
  return px >= r.x and px <= r.x + r.w and py >= r.y and py <= r.y + r.h
end

function M.is_walkable(px, py, room)
  if not M.point_in_polygon(px, py, room.walk_area) then
    return false
  end
  for _, ob in ipairs(room.obstacles or {}) do
    if M.point_in_rect(px, py, ob) then
      return false
    end
  end
  return true
end

local function closest_on_segment(px, py, ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local len2 = dx * dx + dy * dy
  if len2 == 0 then return ax, ay end
  local t = ((px - ax) * dx + (py - ay) * dy) / len2
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  return ax + t * dx, ay + t * dy
end

function M.clamp_to_walkable(px, py, room)
  if M.is_walkable(px, py, room) then return px, py end
  local poly = room.walk_area
  if not poly or #poly < 3 then return px, py end
  local bx, by, best_d2 = poly[1][1], poly[1][2], math.huge
  local j = #poly
  for i = 1, #poly do
    local cx, cy = closest_on_segment(px, py, poly[j][1], poly[j][2], poly[i][1], poly[i][2])
    local d2 = (px - cx)^2 + (py - cy)^2
    if d2 < best_d2 then
      best_d2, bx, by = d2, cx, cy
    end
    j = i
  end
  return math.floor(bx + 0.5), math.floor(by + 0.5)
end

local function cell_key(gx, gy)
  return gx * 10000 + gy
end

--- Returns array of `{ x, y }` waypoints from `(sx, sy)` to `(tx, ty)` using 8-way A*.
function M.find_path(sx, sy, tx, ty, room, cell_size)
  cell_size = cell_size or 20
  local goal_x, goal_y = M.clamp_to_walkable(tx, ty, room)
  local w = room.width or 640
  local h = room.height or 360
  local cols = math.floor(w / cell_size)
  local rows = math.floor(h / cell_size)

  local function to_grid(x, y)
    local gx = math.max(0, math.min(cols - 1, math.floor(x / cell_size)))
    local gy = math.max(0, math.min(rows - 1, math.floor(y / cell_size)))
    return gx, gy
  end
  local function to_world(gx, gy)
    return gx * cell_size + cell_size * 0.5, gy * cell_size + cell_size * 0.5
  end

  local sgx, sgy = to_grid(sx, sy)
  local tgx, tgy = to_grid(goal_x, goal_y)

  -- If target cell is blocked (e.g. obstacle edge), find nearest walkable neighbor cell.
  local wx0, wy0 = to_world(tgx, tgy)
  if not M.is_walkable(wx0, wy0, room) then
    local best_gx, best_gy, best_d = tgx, tgy, math.huge
    for dy = -2, 2 do
      for dx = -2, 2 do
        local ngx, ngy = tgx + dx, tgy + dy
        if ngx >= 0 and ngx < cols and ngy >= 0 and ngy < rows then
          local wx, wy = to_world(ngx, ngy)
          if M.is_walkable(wx, wy, room) then
            local d = dx * dx + dy * dy
            if d < best_d then
              best_d, best_gx, best_gy = d, ngx, ngy
            end
          end
        end
      end
    end
    tgx, tgy = best_gx, best_gy
  end

  if sgx == tgx and sgy == tgy then
    return { { x = goal_x, y = goal_y } }
  end

  local open = { { gx = sgx, gy = sgy, g = 0, f = math.abs(tgx - sgx) + math.abs(tgy - sgy) } }
  local open_map = { [cell_key(sgx, sgy)] = true }
  local g_score = { [cell_key(sgx, sgy)] = 0 }
  local came_from = {}
  local closed = {}

  local dirs = {
    { 1, 0, 1.0 }, { -1, 0, 1.0 }, { 0, 1, 1.0 }, { 0, -1, 1.0 },
    { 1, 1, 1.414 }, { -1, 1, 1.414 }, { 1, -1, 1.414 }, { -1, -1, 1.414 },
  }

  local found_key = nil
  local iter = 0
  while #open > 0 and iter < 2000 do
    iter = iter + 1
    local best_i = 1
    for i = 2, #open do
      if open[i].f < open[best_i].f then best_i = i end
    end
    local cur = table.remove(open, best_i)
    local ck = cell_key(cur.gx, cur.gy)
    open_map[ck] = nil
    if cur.gx == tgx and cur.gy == tgy then
      found_key = ck
      break
    end
    closed[ck] = true

    for _, d in ipairs(dirs) do
      local ngx, ngy = cur.gx + d[1], cur.gy + d[2]
      if ngx >= 0 and ngx < cols and ngy >= 0 and ngy < rows then
        local nk = cell_key(ngx, ngy)
        if not closed[nk] then
          local wx, wy = to_world(ngx, ngy)
          local is_goal = (ngx == tgx and ngy == tgy)
          if is_goal or M.is_walkable(wx, wy, room) then
            local ng = cur.g + d[3]
            if not g_score[nk] or ng < g_score[nk] then
              came_from[nk] = { ck = ck, gx = cur.gx, gy = cur.gy }
              g_score[nk] = ng
              local hval = math.sqrt((tgx - ngx)^2 + (tgy - ngy)^2)
              if not open_map[nk] then
                open[#open + 1] = { gx = ngx, gy = ngy, g = ng, f = ng + hval }
                open_map[nk] = true
              end
            end
          end
        end
      end
    end
  end

  if not found_key then
    return { { x = goal_x, y = goal_y } }
  end

  local raw = {}
  local k = found_key
  local gx, gy = tgx, tgy
  while k and k ~= cell_key(sgx, sgy) do
    local wx, wy = to_world(gx, gy)
    table.insert(raw, 1, { x = wx, y = wy })
    local prev = came_from[k]
    if not prev then break end
    k, gx, gy = prev.ck, prev.gx, prev.gy
  end
  if #raw > 0 then
    raw[#raw] = { x = goal_x, y = goal_y }
  end
  return raw
end

return M
