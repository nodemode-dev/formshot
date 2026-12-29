# Padauk, 1.2 m across: four leaves matched around a centre, fiery orange-red, waxed and polished by hand
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
t    = tiles(count=(2, 2), gap=0, bevel=0, seed=1)
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=6, ring_warp=0.35, fiber_scale=240, fiber_strength=0.55, knots=0, checks=0.03, direction="y", seed=6)
r, q = tile_random(t.id, seed=7).value, tile_random(t.id, seed=8).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=9).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#6e2413"), (0.33, "#91381d"), (0.67, "#b0522c"), (1.0, "#c56d42")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#6e2413", w.knots * 0.7), "#c56d42", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
half = mirror(mirror(body, axis="x"), axis="y")
material(relief=0.0006, tile_size=1.2, base=surface(albedo=half, roughness=mirror(0.32 + 0.15 * (1 - line) + 0.2 * soft, axis="x"), height=0.5 + 0.3 * mirror(mirror(w.height, axis="x"), axis="y")))
