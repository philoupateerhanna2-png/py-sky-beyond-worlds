# PY SKY: Beyond Worlds - asset licences

## Textures
All surface textures are from Poly Haven (https://polyhaven.com), released under
CC0 1.0 Universal (public domain dedication). No attribution is required; it is
given here anyway.

Downloaded 1K JPG (diffuse, OpenGL normal, roughness) on 2026-12-31:

| File prefix      | Poly Haven asset    | URL |
|------------------|---------------------|-----|
| rocky_terrain    | Rocky Terrain       | https://polyhaven.com/a/rocky_terrain |
| dry_ground_01    | Dry Ground 01       | https://polyhaven.com/a/dry_ground_01 |
| gravel           | Gravel              | https://polyhaven.com/a/gravel |
| coast_sand_01    | Coast Sand 01       | https://polyhaven.com/a/coast_sand_01 |
| sparse_grass     | Sparse Grass        | https://polyhaven.com/a/sparse_grass |
| snow_01          | Snow 01             | https://polyhaven.com/a/snow_01 |
| metal_plate      | Metal Plate         | https://polyhaven.com/a/metal_plate |

Licence text: https://polyhaven.com/license (CC0 1.0 Universal).

## Textures added for the astronaut and the ship (design pass)

From ambientCG (https://ambientcg.com), released under CC0 1.0 Universal
(public domain dedication). Downloaded 2027-01-01, 1K JPG sets (colour, OpenGL
normal, roughness, metalness). Licence text:
https://docs.ambientcg.com/license/ (CC0 1.0 Universal).

| File prefix        | ambientCG asset | URL |
|--------------------|-----------------|-----|
| white_paint        | PaintedMetal003 | https://ambientcg.com/view?id=PaintedMetal003 |
| metal_mid          | Metal027        | https://ambientcg.com/view?id=Metal027 |
| metal_dark         | Metal029        | https://ambientcg.com/view?id=Metal029 |
| paint_red          | PaintedMetal004 | https://ambientcg.com/view?id=PaintedMetal004 |
| suit_weave         | Fabric087       | https://ambientcg.com/view?id=Fabric087 |

Derivatives made in this project from PaintedMetal003_Color.jpg (all CC0, because
the source is CC0):
- white_paint_color_desat.jpg - saturation reduced to 30%, brightness +4%, so the
  white paint reads as paint rather than as stained canvas.
- white_paint_clean.jpg - the desaturated map softened with a blur, for the
  astronaut's suit: the wear in the source read as stains on a suit at play
  distance, and a clean working suit reads better than a blotchy one.
- white_paint_paneled.jpg - the desaturated map with a panel-line grid and rivets
  drawn over it (2x2 breaks per tile plus shorter sub-breaks), for the ship's
  hull: a ten metre hull with no panel breaks has no scale.

Considered and not used: PaintedMetal001 (orange), PaintedMetal002 (blue),
PaintedMetal006 (heavy rust), Foil002 (flat cream, no detail worth the cost).
Foil002 is downloaded in the working set only; it is not in this repo.

## Audio (real recordings, replacing the synthesised bank)

Every file below is CC0 1.0 Universal (public domain dedication) from
OpenGameArt.org. CC0 permits commercial use in a released game and needs no
attribution; the author is named anyway. Licence text:
https://creativecommons.org/publicdomain/zero/1.0/

| Folder / file prefix | What it is | OpenGameArt entry | Author |
|---|---|---|---|
| steps/ (gravel, stone, wood, leaves, mud) | footfalls on five surfaces | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud | tinyworlds |
| digital/ (laser, powerUp, phaserUp, threeTone, zap) | sci-fi weapon and reward cues | https://opengameart.org/content/63-digital-sound-effects-lasers-phasers-space-etc | kenney |
| ui/ (click, rollover, switch) | interface clicks and switches | https://opengameart.org/content/51-ui-sound-effects-buttons-switches-and-clicks | kenney |
| breaking/ (bfh1_breaking, bfh1_falling) | rock break, debris fall, impact | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | rubberduck |
| metal/ (clink, bing, bong) | metal impacts and clinks | https://opengameart.org/content/metal-impact-sounds | bmaczero |
| amb/ocean_*.flac | shore break and wash | https://opengameart.org/content/beach-ocean-waves | qubodup |
| amb/birds-isaiah658.ogg | birdsong bed, 30 s | https://opengameart.org/content/ambient-bird-sounds | isaiah658 |
| amb/amb_outdoor1_loop.ogg | open outdoor ambience, 30 s | https://opengameart.org/content/amb-outside-1 | kresiek-the-furry |
| amb/dark_ambiences/ambience-1.wav | low ambient drone | https://opengameart.org/content/dark-ambiences | johndh, nosycat, ogrebane, pfnienow |
| amb/fire-1.ogg | fire crackle bed | https://opengameart.org/content/fire-crackling | antumdeluge, azorina, stoner-games |
| amb/wind woosh loop.ogg | takeoff swell | https://opengameart.org/content/wind-whoosh-loop | sketchman3 |
| amb/wind_amb.ogg | wind bed, 170 s | https://opengameart.org/content/windy-ambient-noise | some-weirdo |
| ship/engine_*.wav | engine loops | https://opengameart.org/content/racing-car-engine-sound-loops | domasx2 |
| snow/SnowWalk*.ogg | footfalls in snow | https://opengameart.org/content/walking-on-snow-sound | corerupted, ignasd |
| creature/monster.*.ogg | creature growls | https://opengameart.org/content/16-monster-growls | starninjas |
| music/ObservingTheStar.ogg | music bed, 2:14 | https://opengameart.org/content/another-space-background-track | yd |
| music/Spacearray.ogg | music bed, 1:44 | https://opengameart.org/content/deep-space-array | tozan |

Files are re-encoded to Ogg Vorbis at 44.1 kHz for the game and normalised to
-1 dBFS peak. The re-encode is a format change only; the source is CC0 so the
derivative is CC0.

Nothing in this folder was bought. Nothing with an unclear licence was used:
packs whose terms only allow "non-commercial" use, or that restrict standalone
redistribution without an explicit game-use grant, were left out.

## Everything else
Terrain meshes, props, creatures, the astronaut, the ship and the sky shader are
generated procedurally in this project. The sound bank is being moved from
synthesised waveforms to the CC0 recordings listed above; until that is finished
the game still plays the synthesised bank. No third-party meshes or fonts are
included. tools/design_turnaround.gd is the design-pass renderer
that photographs the two models on a plain studio floor.
