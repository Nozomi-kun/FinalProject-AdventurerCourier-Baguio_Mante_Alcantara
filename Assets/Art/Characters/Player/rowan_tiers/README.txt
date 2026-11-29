The Adventurer's Courier - Rowan armor tiers by metal (64x64 frames, rows: 0 down, 1 left, 2 right, 3 up)
Idle 12f, Walk 6f, attack 8f, Hurt 5f, Death 7f.

L1 Crude / Base Metals (Copper, Bronze)      Rowan green tunic + bronze sword, no armor (replaces the old lvl1)
L2 Common Martial Metals (Iron, Steel)       grey steel armor, plain
L3 Specialty (Silver, Cold Iron, Meteoric)   bright silver armor + shoulder plates, NO helmet (bare head)
L4 Mithral   (knight skin) teal-silver great-helm with ridge, orichalcum-tipped spike, glowing visor, fully armored
L5 Adamantite (knight skin) near-black great-helm, ember visor glow, spiked plates, fin crest, crimson cape
L6 Celestial  (knight skin) radiant gold great-helm, cyan visor glow, tall crest, star-flecked indigo cape

body_sheets/lvlN/   : one sheet per animation.   combined_sheets/ : all 6 levels stacked per animation
(level L starts at y=(L-1)*256, direction row r at +r*64).   shadows/, layers_lvl2/ : helpers.
Hurt sheets are a red damage flash by design. Death frames where Rowan lies down only get helmet recolor.
Rebuild: python tools/build_metal_tiers.py <body_sheets> <layers_lvl2> <rowan_green_dir> <out>
Check the CraftPix file license before shipping. Godot .import files are not included (Godot regenerates them).

Note: L4-L6 come from the knight-skin pack (closed helm). L3 was rebuilt without the helmet; the tools/ scripts are the original ones and do not reproduce this edit.
