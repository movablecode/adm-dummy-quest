{
  name: "adm-dummy-quest"
  version: "0.1.0"
  description: "ADQ — minimal dummy quest game for pyro-adm (1 room, 2 actors, A* pathfinding, hotspots, talk/look/use)"
  author: "movablecode"
  min_pyro: "0.9.16"
  entry: "init.lua"
  vm: "main"
  standalone: true

  activation: {
    on_command: {
      "adq:play"
    }
  }

  commands: {
    { id: "adq:play", desc: "ADQ: Play adm-dummy-quest" }
  }

  permissions: {
    fs: true
  }
}
