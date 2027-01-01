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

## Everything else
Terrain meshes, props, creatures, the astronaut, the ship, the sky shader and all
sound are generated procedurally in this project. No third-party meshes, sounds
or fonts are included. tools/design_turnaround.gd is the design-pass renderer
that photographs the two models on a plain studio floor.
