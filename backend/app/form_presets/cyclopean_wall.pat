# Cyclopean wall, 5 m across: huge rough boulders heaped to a wall, small stones wedged in the gaps between them, bleached limestone
grime = 0.4        # weather
chips = 0.7        # how many small stones fill the gaps
m    = masonry(style="rubble", count=(4, 5), length_var=0.85, wear=0.6, seed=641)
s    = stone_faces(id=m.id, size=0.11, seed=642, joint=0.03, proud=0.7, uneven=0.7, broken=0.75, ragged=1.2, pitted=0.5, layered=0.1, worn=0.35)
j    = fill_joints(s.height, id=s.id, size=0.11, seed=643, fill=0.12, smear=0)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=644)
rock = palette(id=s.piece, colors=[(0, "#8d8778"), (0.25, "#a59d8a"), (0.5, "#756f62"), (0.75, "#b7ae99"), (1, "#8b7d68")], size=0.12, seed=645) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=646).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#5e564a" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
p    = rocks(size=0.022, smallest=0.008, large=0.9, amount=0.95, chunky=0.7, rough=0.5, seed=647)
gap  = (1 - j.stone).blur(0.006).smoothstep(0.35, 0.7)
on   = gap * p.height.smoothstep(0.15, 0.25) * (tile_random(p.id, seed=646).value - 1 + chips).smoothstep(0, 0.02)
wall = mix(wall, palette(id=p.id, colors=["#8d8778", "#a59d8a", "#6f685a"], size=0.05, seed=648) * (0.6 + 0.7 * d.tone), on)
wall = wall * mix("#ffffff", "#8f8a7c", fbm(freq=3, octaves=9, gain=0.63, seed=649).levels(0.42, 0.75) * grime)
material(relief=0.11, tile_size=5, base=surface(albedo=wall, roughness=mix(0.94, 0.85, j.stone), height=j.height + 0.28 * p.height * on))
