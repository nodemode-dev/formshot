# Baltic brown granite, 60 cm across: round brown feldspars, each with a greenish rim, packed in black
rims = 0.7         # how clear the green rims are
w    = worley(scale=15, bend=0.45, seed=1)
r    = tile_random(w.id, seed=2).value
s    = tile_random(w.id, seed=3).value
edge = w.border + 0.05 * (fbm(freq=60, octaves=4, gain=0.7, seed=4) - 0.5) - 0.12 * r
eye  = edge.smoothstep(0.03, 0.06)
core = edge.smoothstep(0.1, 0.14)
g    = worley(scale=110, bend=0.6, seed=5)
grain = tile_random(g.id, seed=6).value
d    = fine_detail(size=0.012, specks=0.4, pits=0.06, seed=7)
brown = mix("#5a3527", "#94604a", 0.6 * s + 0.4 * grain) * (0.6 + 0.8 * d.tone)
rim  = mix("#4c4a3d", "#77715c", grain)
bed  = ramp(grain, [(0, "#17171a"), (0.55, "#2c2a2a"), (0.82, "#5b5148"), (0.94, "#8c8378")], interpolation="constant")
stone = mix(bed, mix(brown, mix(brown, rim, rims), 1 - core), eye)
material(relief=0.0004, tile_size=0.6, base=surface(albedo=stone, roughness=0.09 + 0.08 * d.tone + 0.04 * grain, height=0.5 + 0.1 * d.height))
