# Vinyl siding, 1.6 m across: double-four profile in sand, printed-in wood grain that repeats too neatly, water marks
marks = 0.35       # chalky water marks
t    = tiles(count=(1, 8), gap=0, bevel=0, align="edge")
v    = t.uv.y
r    = tile_random(t.id, seed=1).value
prof = 0.2 + 0.72 * v - 0.6 * v.smoothstep(0.95, 1.0)
grain = repeat(warp(aniso_noise(scale=(3, 40), octaves=3, gain=0.6, seed=2), amount=0.02, freq=4, seed=3), count=2)
run  = aniso_noise(scale=(46, 3), octaves=5, gain=0.7, seed=4)
soft = fbm(freq=4, octaves=6, gain=0.62, seed=5)
dirt = v.smoothstep(0.12, 0.0)
col  = mix("#bca987", "#d8c8a8", 0.4 * soft + 0.4 * grain + 0.2 * r)
col  = mix(col, "#e9e3d5", run.smoothstep(0.55, 0.8) * marks * 0.6)
material(relief=0.016, tile_size=1.6, base=surface(albedo=mix(col, "#4e4636", dirt * 0.7), roughness=0.42 + 0.14 * grain + 0.1 * soft, height=prof + 0.035 * grain))
