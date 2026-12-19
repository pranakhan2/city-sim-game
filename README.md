# City Sim Game (working title)

A cosy 3D city builder and family life sim. Build a town, move a family in
and make their lives better - paid for not by waiting or spending real money,
but by playing short casual mini-games (match-3, memory, merge and more)
hosted by the buildings in your city.

- Premium: one-time unlock, no ads, no energy, no timers.
- Desktop, mobile and web. Mouse, keyboard and touch.
- Built with **Godot 4.7.2** and typed GDScript, using the `gl_compatibility`
  renderer so it runs everywhere.

Design: [docs/DESIGN.md](docs/DESIGN.md) · Architecture and APIs:
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) · Contributor guide:
[CLAUDE.md](CLAUDE.md)

## Status
Milestone 1 (Foundation): core systems, save/load, economy, placeholder city
view with camera controls, HUD, main menu, shared mini-game framework and an
example mini-game. Debug builds show **+Reward** and **Play** buttons in the
city HUD to exercise the economy and mini-game loop.

## Running
```sh
godot --path .            # run the game (opens the main menu)
godot -e --path .         # open the editor
```
Run any scene on its own (e.g. a mini-game) with
`godot --path . res://minigames/example/example_minigame.tscn`.

Controls in the city: drag to pan, pinch / mouse wheel / `+` `-` to zoom,
two-finger twist / right-drag / `Q` `E` to rotate, `WASD` or arrows to pan.

## Testing
```sh
tools/run_tests.sh            # all smoke tests (headless, a few seconds)
tools/run_tests.sh economy    # only test files whose name contains "economy"
godot --headless --path . --import   # quick parse/import check
```
Tests live in `tests/test_*.gd` and extend `TestCase`
(`tests/framework/test_case.gd`). They never touch your real save.

## Screenshots
```sh
tools/screenshot.sh res://city/city.tscn screenshots/city.png
tools/screenshot.sh res://ui/main_menu/main_menu.tscn screenshots/menu_phone.png 720x1280
```
Uses `xvfb-run` and software OpenGL, so it works on a headless machine.
`screenshots/` is git-ignored.

## Folder map
```
core/              Autoloads: EventBus, GameData, GameState, Economy, SaveManager, SceneRouter
  art/             PlaceholderArt - procedural placeholder meshes (swap for real art later)
  camera/          CameraRig - pan/zoom/rotate with mouse, keys and touch
city/              City view (currently a placeholder scene)
family/            Family members and needs (Milestone 3)
home/              Home interior (Milestone 5)
minigames/common/  MinigameBase, MinigameResult, results panel, pause menu
minigames/example/ "Tap Rush" - template showing how to build a mini-game
ui/                Theme, HUD, main menu
data/              Tunable JSON data: resources, levels, rewards, buildings, minigames
tests/             Smoke tests + tiny test framework
tools/             run_tests.sh, screenshot.sh, build_theme.gd
docs/              Design and architecture
```

## Changing the UI theme
Edit the constants in `ui/theme/theme_builder.gd`, then regenerate:
`godot --headless --path . -s tools/build_theme.gd`.
