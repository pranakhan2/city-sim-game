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
Milestone 1 (Foundation): core systems, save/load, economy, camera, HUD, main
menu, shared mini-game framework.
Milestone 2 (City builder): grid city with roads, 20 buildings over levels
1-8, build catalogue with placement ghost, road painting, bulldoze/move,
building info cards that launch hosted mini-games. Debug builds show a
**+Reward** button in the city HUD.
Milestone 3 (Family): the Pebblebrooks (Ada, Rowan and Pip) live in the
city. Their five needs fall slowly while the city is open; they walk the
roads to buildings that help, show a thought bubble ("Food?") when nothing
in town does, and earn city xp while the family is happy. Tap a member for
their card (needs, Care with supplies, Follow, Send to...); the heart on the
HUD shows family happiness and opens the family list.
Milestone 5a (Home): tap the family house and **Enter home** to decorate
the inside. Buy, place, turn, move and sell ~20 pieces of furniture
(seating, beds, kitchen, fun, decor, plants) with coins and materials.
Furniture decides how well the house restores the family's needs - the
**Home comfort** summary shows each need's rating and previews what an
item would change. Family members who are at home stand by their
favourite furniture; tap them for their card. Settings (main menu) has
camera rotate speed, invert rotation and a reset-save option.
Onboarding and QA pass: new players get a short, skippable guide - the
family welcomes them, then small goals (lay a road, build the café, play
Café Match, check the family's needs, visit the home), each with a small
reward. Afterwards a "Next:" chip under the HUD always suggests what to do
("Pip wants some fun - build something for Fun", "Reach level 3 to unlock
the Market Hall"). The free level cap is shown on the level chip, full-game
mini-games explain why they are locked, level-ups earned in a mini-game are
announced back in the city, and the economy was retuned (see
[docs/BALANCE.md](docs/BALANCE.md)).

## Running
```sh
godot --path .            # run the game (opens the main menu)
godot -e --path .         # open the editor
```
Run any scene on its own (e.g. a mini-game) with
`godot --path . res://minigames/example/example_minigame.tscn`.

Controls in the city: drag to pan, pinch / mouse wheel / `+` `-` to zoom,
two-finger twist / right-drag / `Q` `E` to rotate, `WASD` or arrows to pan.
Tap a building for its info card. **Build** opens the catalogue: pick a
building, tap where it goes, then tap it again (or press Place). Drag from
the road ghost to draw a line of road. `R` rotates, `Enter` places, `Esc`
backs out. **Bulldoze** (in the catalogue) moves or removes buildings.
Tap a family member for their card; **Send to...** then tap a building to
send them there; **Follow** keeps the camera on them (drag the map to stop).
A building's card lists who is inside - tap a name for their card.

In the home: drag to pan, pinch / wheel to zoom. **Decorate** opens the
furniture catalogue; tap a spot, then tap the item again (or press Buy).
Tap a placed item to Move, Rotate or Sell it (half the cost back).
**Back to city** returns.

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
city/              City scene: grid rules, CityMap API, view, build tools
family/            Family: needs rules, members, walking characters, controller
home/              Home interior: furniture grid and comfort rules, room view, decorating
minigames/common/  MinigameBase, MinigameResult, results panel, pause menu
minigames/example/ "Tap Rush" - template showing how to build a mini-game
ui/                Theme, HUD, main menu, settings, build menu, home menus, info card, toast, widgets
  onboarding/      First-time guide (Onboarding autoload, hint bubble, next-goal chip)
data/              Tunable JSON data: resources, levels, rewards, buildings, city, minigames, needs, family, home, furniture, onboarding
tests/             Smoke tests + tiny test framework
tools/             run_tests.sh, screenshot.sh, build_theme.gd
docs/              Design, architecture and balance notes
```

## Changing the UI theme
Edit the constants in `ui/theme/theme_builder.gd`, then regenerate:
`godot --headless --path . -s tools/build_theme.gd`.
