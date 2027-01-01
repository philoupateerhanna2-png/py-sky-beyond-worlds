# PY SKY: Beyond Worlds

A first-person exploration and survival game made with Godot 4.3. You touch down
on an uncharted world with a damaged explorer ship, survey it on foot, mine what
the ground gives up, build what you need, and fly on to the next world.

## Running it

- Windows: unzip the release and run `PYSky.exe`. No install, no dependencies.
- From source: open `project.godot` in Godot 4.3 and press F5.
- Web: the web export serves `index.html` from any static host.

## Play in your browser

The same game runs on a phone or a laptop with no download: https://philoupateerhanna2-png.github.io/py-sky-beyond-worlds/

Open it in landscape. On a touch device the on-screen stick and buttons switch on by themselves; on a desktop it uses mouse and keyboard. First load is about 39 MB.

## Controls

The in-game Controls screen (`H`) lists the full map, split by where you are.

On foot: `WASD` move, `SHIFT` run, `SPACE` jump and hold to jetpack, mouse to
look, left click to fire, hold `E` to gather, `I` satchel, `C` fabricator,
`U` suit upgrades.

Ship on the ground: `W/S` throttle, `A/D` nose wheel, `SPACE` brake, `SHIFT`
takeoff thrust, `G` gear, `L` lights, `T` engine mode, `X` shields, `V` arm
weapons, `F` out of the ship.

Ship in the air: `W/S` throttle, mouse to pitch and yaw, `A/D` roll, `Q/E`
rudder, `SPACE/CTRL` climb and descend, `SHIFT` boost, hold `ALT` to look.

Ship in space: `Q/E` strafe, `SPACE/CTRL` thrust up and down, `SHIFT`
afterburner, `Z` inertial dampers, `TAB` target, left click to fire.

Anywhere: `M` orbital chart, `P` graphics, `H` controls, `BACKSPACE` ends the
teaching, `F5` saves, `F9` loads, `ESC` opens the menu.

## Layout

- `scripts/` gameplay, ship, world, HUD and menus
- `shaders/` sky, terrain and effect shaders
- `textures/` surface maps
- `tests/` headless test runner, run `tests/test_runner.tscn`

## Assets and licence

The code, models, shaders and UI in this project are original work. Third-party
assets are CC0; `LICENSES.md` lists each one with its source.
