# Mahogany, 1.2 m across: narrow leaves slipped side by side, deep red with ribbon stripes, under clear lacquer
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.15        # worn and faded patches
t    = tiles(count=(6, 1), gap=0.0006, bevel=0.0004, seed=1)
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=6, ring_warp=0.35, fiber_scale=240, fiber_strength=0.45, knots=0, checks=0.03, direction="y", seed=6)
r, q = tile_random(t.id, seed=7).value, tile_random(t.id, seed=8).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=9).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#4a1f16"), (0.33, "#642d1f"), (0.67, "#7f3e2a"), (1.0, "#975339")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#4a1f16", w.knots * 0.7), "#975339", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
half = body
material(relief=0.0006, tile_size=1.2, base=surface(albedo=half, roughness=mirror(0.16 + 0.08 * (1 - line) + 0.2 * soft, axis="x"), height=0.5 + 0.3 * w.height))
