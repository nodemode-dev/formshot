# Grey barn wood, 2 m across: wide floor boards of random length, silvered by decades of weather, left bare
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
t    = planks(count=(2, 8), length_var=0.8, gap=0.002, bevel=0.003, height_var=0.1, wear=0.3, width_var=0.3, seed=1)
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=9, ring_warp=0.35, fiber_scale=240, fiber_strength=0.9, knots=0.35, checks=0.4, seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#4f4a44"), (0.33, "#6e6860"), (0.67, "#8d877d"), (1.0, "#aaa398")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#4f4a44", w.knots * 0.7), "#aaa398", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=2, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.78 + 0.1 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.3 * w.height) * face))
