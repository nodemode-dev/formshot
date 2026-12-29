# Sun surface, 1000 m across: boiling cells of hot gas like bright rice grains with dark lanes between, white points in the seams
heat = 0.6         # brightness of the glow
a    = worley(scale=15, bend=0.35, seed=261)
b    = worley(scale=33, bend=0.3, seed=262)
q    = tile_random(a.id, seed=263).value
cell = a.border.smoothstep(-0.05, 0.34)
sub  = b.border.smoothstep(0, 0.12)
fine = warp(fbm(freq=40, octaves=5, gain=0.7, seed=264), amount=0.01, freq=12, octaves=2, seed=265)
big  = fbm(freq=3, octaves=4, gain=0.5, seed=266)
pt   = scatter(density=1 - cell, count=1700, size=0.0035, scale=(0.3, 1), softness=1, seed=267).height
v    = cell * (0.62 + 0.3 * q) * (0.78 + 0.22 * sub) + 0.22 * (fine - 0.5) + 0.25 * (big - 0.5)
col  = ramp(v, [(0, "#6d2a12"), (0.25, "#b5531a"), (0.5, "#e08a2a"), (0.75, "#f0bf56"), (1, "#f0e2a8")])
em   = ramp(v, [(0, "#7a2004"), (0.3, "#c8480c"), (0.6, "#ff8a1c"), (0.95, "#ffe08a")]) + mix("#000000", "#ffffff", pt * 0.6)
material(relief=0.008, tile_size=1000, base=surface(albedo=col, roughness=0.9, height=v, emissive=em * (0.3 + 1.6 * heat)))
