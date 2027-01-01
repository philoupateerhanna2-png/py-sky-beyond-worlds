# PY SKY: Beyond Worlds

A first-person space exploration game made with Godot 4.3. You land on a planet, walk its surface, mine deposits, craft, fly your ship back out through the atmosphere into orbit, fight raiders on the way, and dive down onto the next world. Planet to planet is one continuous trip: no loading screens, no arena.

## Play it (Windows)

1. Open the [Releases](../../releases) page.
2. Download `PYSky-windows.zip` from the latest release.
3. Unzip it and run `PYSky.exe`.

There is nothing to install. The game saves to your Windows user folder.

## Play in your browser

The same game runs on a phone or a laptop with no download: https://philoupateerhanna2-png.github.io/py-sky-beyond-worlds/

Open it in landscape. On a touch device the on-screen stick and buttons switch on by themselves; on a desktop it uses mouse and keyboard. First load is about 39 MB.

## Controls

Press **H** in game for the full key map, split by context: on foot, ship on the ground, ship in atmosphere, ship in space, and the keys that work anywhere.

The first run teaches the basics one step at a time, in the world. A saved game skips the teaching; you can replay it from the menu.

## Run from source

Requires Godot 4.3.

1. Clone this repo.
2. Open the folder in Godot 4.3.
3. Press F5 to run.

To build the Windows executable: Project > Export > Windows Desktop.

## Tests

The project ships with its own test runner:

```
godot --headless --path . tests/test_runner.tscn
```

It prints `RESULT: PASS` or `RESULT: FAIL` with the failing check.

## Assets

Third-party assets and their licences are listed in [LICENSES.md](LICENSES.md). All imported art and audio is CC0.
