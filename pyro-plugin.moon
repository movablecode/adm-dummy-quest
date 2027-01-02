{
  name: "adm-dummy-quest"
  version: "0.3.1"
  description: "ADQ — minimal dummy quest game powered by pyro-adm (1 room, 2 actors, 8-dir sprites, A* pathfinding, hotspots, talk/look/use)"
  author: "movablecode"
  min_pyro: "0.9.16"
  entry: "init.lua"
  vm: "main"
  standalone: true

  dependencies: {
    adm: ">=0.2.0"
  }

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
