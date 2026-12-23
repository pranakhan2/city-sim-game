# City Sim Game (working title)

A cosy 3D city builder and family life sim. Build a town around a single
newcomer, help them make friends, fall in love and grow a family of any
kind over generations - paid for not by waiting or spending real money,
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
building info cards that launch hosted mini-games.
Milestone 3 (Family): residents live in the city (originally a fixed
family; now generational - see "Residents" below). Their five needs fall slowly while the city is open; they walk the
roads to buildings that help, show a thought bubble (what they need) when nothing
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
interface size, camera rotate speed, invert rotation and a reset-save option.
Residents (generational life sim): a new game starts with one random
adult resident (name, looks, trait, gender and pronouns, who they are
attracted to). Named neighbours stroll between cafés, parks and other
social places; say hello, chat, give gifts, hang out and go on dates.
Friendships grow into dating, partners, moving in and a wedding (any
couple; people who aren't attracted to each other stay friends). Anyone
can adopt; a couple living together can also welcome a baby; you name the
child. Children grow up (child, teen, adult, elder) while you play, elders
pass away gently and heirs carry on - if nobody is left, a newcomer moves
into the same town. The family tree keeps every generation. Settings has
"Pause aging". Old saves are migrated.
Onboarding and QA pass: new players get a short, skippable guide - the
newcomer welcomes them by name, then small goals (lay a road, build the
café, play Café Match, check their needs, visit the home, meet a
neighbour), each with a small reward. Afterwards a "Next:" chip under the HUD always suggests what to do
("Pip wants some fun - build something for Fun", "Reach level 3 to unlock
the Market Hall"). The free level cap is shown on the level chip, full-game
mini-games explain why they are locked, level-ups earned in a mini-game are
announced back in the city, and the economy was retuned (see
[docs/BALANCE.md](docs/BALANCE.md)).
City life and finding games: buildings that host a mini-game wear a
turquoise rooftop play sign and a floating badge with the game's icon
(bobbing when playable, greyed with a padlock when it needs the full game,
amber with "!" when it has no road); tap the badge to open the building.
The **Games** button on the HUD lists every mini-game - Play it, **Go**
to where it is hosted (again to cycle through copies), or Build its host
first. Little cars (keeping to the right) and townsfolk now bustle round
the roads, more as the town grows; they are purely decoration.

## Running
```sh
godot --path .            # run the game (splash, then the main menu)
godot -e --path .         # open the editor
```
Run any scene on its own (e.g. a mini-game) with
`godot --path . res://minigames/example/example_minigame.tscn`.

The game opens on a short animated splash (tap, click or press any key to
skip) whose logo glides into the main menu. The menu shows a slowly
circling 3D town - your own city once it has a few buildings, otherwise a
little island town - with **Continue** (and a summary of your save) or
**New Game**, plus Settings, About (how to play, controls, credits,
version) and Quit on desktop. The working title and version live only in
`project.godot` (`application/config/name` / `config/version`).

The interface sizes itself to the physical screen (phone, tablet, desktop);
Settings > **Interface size** makes everything smaller or larger. See "UI
scale" in `docs/ARCHITECTURE.md`.

Controls in the city: drag to pan, pinch / mouse wheel / `+` `-` to zoom,
two-finger twist / right-drag / `Q` `E` to rotate, `WASD` or arrows to pan.
Tap a building for its info card. **Build** (bottom right) opens the catalogue: pick a
building, tap where it goes, then tap it again (or press Place). Drag from
the road ghost to draw a line of road. `R` rotates, `Enter` places, `Esc`
backs out. The bin (**Bulldoze**, in the catalogue) moves or removes buildings.
Tap a resident for their card (needs, who they are close to, care, People,
Grow the family); tap a neighbour for theirs (Say hello, interactions, the next
romantic step). The heart on the HUD opens the household panel (People,
Family tree, Grow the family). **Send to...** on a resident's card, then tap a building to
send them there; the eye (**Follow**) keeps the camera on them (drag the map to stop).
A building's card lists who is inside - tap a name for their card.
**Games** lists every mini-game with Play / Go / Build.

In the home: drag to pan, pinch / wheel to zoom. **Decorate** opens the
furniture catalogue; tap a spot, then tap the item again (or press Buy).
Tap a placed item to Move, Rotate or Sell it (half the cost back).
**City** returns.

## Debug mode
A hidden playtest toolbox that works in every build, including the web
release and on phones. Normal players never see it.

**Turning it on**
- Tap the version number (bottom-right of the main menu, e.g. "v0.1.0")
  **7 times quickly**. A "Debug mode on" message appears with a small red
  bug button. This is remembered on that device. Works with touch and mouse,
  and inside the hosted (iframe) playtest page.
- Web: add `?debug=1` to the page address (only for that visit; `?debug=0`
  forces it off). This may not work when the game is embedded in another page.
- Desktop: `godot --path . -- --debug-mode` (or `--no-debug-mode`).
- It is on by default when running from the editor (debug builds).

**Using it**: tap the bug (drag it anywhere; it remembers where) or press
F3 / backquote. The panel has tabs:
- **Perf** - an on-screen readout (FPS, frame time average and worst,
  draw calls, objects, primitives, nodes, memory, frame-time graph) that
  stays up with the panel closed, and **Copy / log snapshot**, which prints
  one block of numbers to the console (the browser console on the web) and
  copies it where the browser allows - paste it into a bug report. Static
  memory shows "n/a" in release / web builds.
- **Time** - pause, 1x, 2x, 5x, 20x, and step one frame while paused.
- **Economy** - add/remove coins, materials and supplies, add xp, set the
  city level, full-game unlock (replaces the old Settings switch), unlock
  all buildings and furniture, free building.
- **Games** - play any mini-game straight away (locks ignored). Inside a
  mini-game: live score and star thresholds, **Win 1/2/3 stars** (pays the
  real rewards) and quit.
- **Save** - save, reload, reset, test saves (fresh game, small town level 2,
  big city level 6, end game level 8), export the save as JSON (console,
  clipboard and a text box) and import pasted JSON. Anything that replaces
  your game asks for a second tap.
- **Misc** - hide the game UI for screenshots, hide the debug UI for 5 s,
  mute all audio, skip / restart the first-time guide, build and device
  info, the last 50 warnings and errors, and **Turn debug mode off**.
- **Family** - ageing and friendship time-lapse, Pause aging, pick a
  resident / other person, next life stage, adopt / baby now, pass away
  (one or everyone -> newcomer), start over with a new random resident,
  meet / full points / next step / wedding now, new neighbours, needs.

Other systems can add their own tabs and controls - see "Debug mode" in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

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
(The splash only plays when the menu is the boot scene, so menu
screenshots show the finished menu.)
`screenshots/` is git-ignored.

## Folder map
```
core/              Autoloads: EventBus, GameData, GameState, Economy, SaveManager, UiScale, SceneRouter, DebugMode
  debug/           Debug mode: on/off, control registry, cheats, test-save presets
  art/             PlaceholderArt - procedural placeholder meshes (swap for real art later)
  camera/          CameraRig - pan/zoom/rotate with mouse, keys and touch
city/              City scene: grid rules, CityMap API, view, build tools, play badges, Games list logic
  ambient/         Cosmetic cars and townsfolk (lanes, population scaling, traffic, crowd)
family/            Residents: model, life stages, relationships, household rules, migration, characters, controller
home/              Home interior: furniture grid and comfort rules, room view, decorating
minigames/common/  MinigameBase, MinigameResult, results panel, pause menu, shared HUD and star meter
minigames/example/ "Tap Rush" - template showing how to build a mini-game
ui/                Style tokens, icons and theme, HUD, splash, main menu, settings, build menu, Games list, home menus, info card, toast, widgets
  onboarding/      First-time guide (Onboarding autoload, hint bubble, next-goal chip)
  debug/           Debug overlay: bug button, panel and its tabs, perf readout
data/              Tunable JSON data: resources, levels, rewards, buildings, city, minigames, needs, family, home, furniture, onboarding, markers, ambient
tests/             Smoke tests + tiny test framework
tools/             run_tests.sh, screenshot.sh, build_theme.gd, build_boot_splash.gd
docs/              Design, architecture and balance notes
```

## Changing the UI style
The look ("Paper Town") is defined by the tokens in `ui/style/ui_style.gd`:
colours, text sizes, gaps, corners, outline and shadow. Change them there -
every screen follows - then regenerate the editor's copy of the theme:
`godot --headless --path . -s tools/build_theme.gd`.

To use another display font (e.g. Lilita One or Baloo 2), put its .ttf in
`ui/fonts/` and set `DISPLAY_FONT_PATH` in the same file to it; titles
and big numbers then use it. `BODY_FONT_PATH` does the same for all other text.
Icons are in `ui/style/ui_icons.gd`. See "UI style" in `docs/ARCHITECTURE.md`
for the widget kit and the rules for new screens.

## Changing the logo or the game's name
The logo is drawn in code (`ui/widgets/game_logo.gd`) and reads the title
from `application/config/name`. After changing either, regenerate the boot
splash image (also the web build's loading screen):
`xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/build_boot_splash.gd`.
