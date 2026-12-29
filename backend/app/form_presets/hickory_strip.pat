# Hickory, 1.6 m across: strips of three widths, cream and brown in the same board, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
t    = planks(count=(2, 12), length_var=0.9, gap=0.0014, bevel=0.0015, height_var=0.05, wear=0.15, width_var=0.5, seed=1)
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=9, ring_warp=0.35, fiber_scale=240, fiber_strength=0.5, knots=0.2, checks=0.03, seed=6)
r, q = tile_random(t.id, seed=7).value, tile_random(t.id, seed=8).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=9).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#6a4528"), (0.33, "#96693f"), (0.67, "#c09a68"), (1.0, "#e0c594")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#6a4528", w.knots * 0.7), "#e0c594", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.6, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
