-- game/script.lua — ADQ minimal test dialogue & actions
return {
  talk_guide = {
    { speaker = "alex",  style = "bubble", text = "Hey Guide! Ready to test ADM?" },
    { speaker = "guide", style = "bubble", text = "Sure am! Check the sign or use the door." },
    { speaker = "guide", style = "bubble", text = "Door is unlocked now. Go ahead!" },
    { set_flag = "met_guide", value = true },
  },
  look_guide = {
    { speaker = "alex", style = "bubble", text = "Our trusty ADQ guide NPC." },
  },
  look_sign = {
    { speaker = "alex", style = "cutscene", text = "ADQ: Click floor to pathfind around the crate." },
  },
  look_door = {
    { speaker = "alex", style = "bubble", text = "Exit door. Better talk to Guide first." },
  },
  use_door = {
    { require_flag = "met_guide", else_text = "Locked! Talk to Guide first." },
    { speaker = "alex", style = "cutscene", text = "Door opened! ADQ milestone complete!" },
    { set_flag = "room_cleared", value = true },
  },
}
