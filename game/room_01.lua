-- game/room_01.lua — ADQ first room (640x360 logical, 2x scaled = 1280x720)
return {
  id = "room_01",
  title = "ADQ Room 01 — Courtyard",
  width = 640,
  height = 360,
  bg = "assets/bg_room1.png",
  walk_area = {
    { 36, 200 },
    { 604, 200 },
    { 620, 344 },
    { 20, 344 },
  },
  -- Central pillar/crate obstacle so A* pathfinding visibly routes around it
  obstacles = {
    { x = 285, y = 232, w = 70, h = 48, label = "Crate" },
  },
  scale = {
    y_far = 200,
    y_near = 344,
    s_far = 0.85,
    s_near = 1.05,
  },
  spawns = {
    {
      id = "alex",
      name = "Alex",
      x = 120,
      y = 280,
      dir = "right",
      speed = 135,
      reach = 64,
      w = 32,
      h = 56,
      -- 8-direction sprite spec v0.2: 5 canonical keys (half-sides fall back to nearest
      -- existing 4-dir PNG until dedicated artwork exists); 3 right-side dirs derive via flip_x.
      sprites = {
        front      = "assets/alex_down.png",
        front_left = { path = "assets/alex_down.png", allow_flip = true, flip_gives = "front_right" },
        left       = { path = "assets/alex_l.png",    allow_flip = true, flip_gives = "right" },
        back_left  = { path = "assets/alex_up.png",   allow_flip = true, flip_gives = "back_right" },
        back       = "assets/alex_up.png",
      },
    },
    {
      id = "guide",
      name = "Guide",
      x = 460,
      y = 270,
      dir = "left",
      speed = 90,
      reach = 60,
      w = 32,
      h = 56,
      talk_script = "talk_guide",
      look_script = "look_guide",
      sprites = {
        front      = "assets/guide_down.png",
        front_left = { path = "assets/guide_down.png", allow_flip = true, flip_gives = "front_right" },
        left       = { path = "assets/guide_l.png",    allow_flip = true, flip_gives = "right" },
        back_left  = { path = "assets/guide_up.png",   allow_flip = true, flip_gives = "back_right" },
        back       = "assets/guide_up.png",
      },
    },
  },
  hotspots = {
    {
      id = "sign",
      label = "SIGN",
      kind = "object",
      default_verb = "LOOK",
      rect = { x = 190, y = 112, w = 72, h = 58 },
      walk_to = { 226, 212 },
      look_script = "look_sign",
    },
    {
      id = "door",
      label = "DOOR",
      kind = "door",
      default_verb = "USE",
      rect = { x = 528, y = 96, w = 76, h = 114 },
      walk_to = { 548, 224 },
      look_script = "look_door",
      use_script = "use_door",
    },
  },
}
