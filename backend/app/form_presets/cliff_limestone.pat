# Limestone cliff, 3 m across: level beds with upright joints
broken = 0.6       # depth of the fissures
flow = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=23) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=24) - 0.5)
big  = worley(scale=12, stretch=3, along="x", bend=0.5, seed=25)
a    = warp(big.border, by=flow, amount=0.1)
b    = warp(worley(scale=20, stretch=2, along="x", bend=0.5, seed=26).border, by=flow, amount=0.06)
q    = tile_random(big.id, seed=27).value
rock = fbm(freq=8, octaves=9, gain=0.62, mode="ridged", seed=28)
d    = fine_detail(size=0.03, specks=0.45, pits=0.35, cracks=0.3, seed=29)
h    = 0.35 * a.smoothstep(0, 0.2) * broken + 0.2 * b.smoothstep(0, 0.15) + 0.2 * q.blur(0.004) + 0.35 * rock
col  = palette(colors=[(0.0, "#bdb29a"), (0.33, "#cdc3ad"), (0.67, "#a89d86"), (1.0, "#ddd5c2")], size=0.2, speckle=0.4, seed=30) * (0.35 + 0.4 * h + 0.75 * d.tone)
material(relief=0.07, tile_size=3, base=surface(albedo=col, roughness=0.93, height=h + 0.05 * d.height))
