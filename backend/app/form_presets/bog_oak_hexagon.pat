# Bog oak, 1.2 m across: hexagon floor blocks, blackened by a thousand years of peat, waxed and polished by hand
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.15        # worn and faded patches
t    = hex(count=(6, 7), gap=0.002, bevel=0.003, height_var=0.08, seed=1)
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=9, ring_warp=0.35, fiber_scale=240, fiber_strength=0.7, knots=0.1, checks=0.4, seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#292522"), (0.33, "#36312c"), (0.67, "#463f39"), (1.0, "#594f47")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#292522", w.knots * 0.7), "#594f47", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.2, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.32 + 0.15 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
