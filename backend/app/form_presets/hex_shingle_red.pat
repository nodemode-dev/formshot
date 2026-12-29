# Hexagonal bitumen shingles, 1.5 m across: brick-red mineral grains, cut shadow lines, bald spots showing black felt
bald = 0.25        # grains washed away
h    = hex(count=(7, 8), gap=0.006, bevel=0.004, height_var=0.25, wear=0.3, seed=1)
r    = tile_random(h.id, seed=2).value
g    = worley(scale=200, seed=3)
q    = tile_random(g.id, seed=4).value
gr   = (1 - g.f1).clamp()
soft = fbm(freq=6, octaves=9, gain=0.7, seed=5)
bare = (soft - 0.8 + 0.4 * bald).smoothstep(0, 0.06) * q.smoothstep(0.3, 0.5)
step = h.uv.y
face = h.height.smoothstep(0.1, 0.5)
col  = ramp(0.6 * q + 0.4 * r, [(0, "#5c2a22"), (0.35, "#86402f"), (0.65, "#a35a45"), (0.85, "#6c3a30"), (1, "#c08a74")]) * (0.6 + 0.6 * gr)
material(relief=0.012, tile_size=1.5, base=surface(albedo=mix("#1e1c1b", mix(col, "#302d2b", bare), face), roughness=0.94, height=face * (0.35 + 0.4 * step + 0.1 * r) + 0.1 * gr * (1 - bare)))
