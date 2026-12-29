# Yacht deck, 90 cm across: narrow teak strips with black rubber caulking, salt-bleached, brushed along the grain
bleach = 0.5       # silver from sun and salt
b    = planks(count=(1, 16), joints=False, gap=0.009, bevel=0.0015, height_var=0.03, wear=0.15, seed=1)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=5, ring_warp=0.25, fiber_scale=300, fiber_strength=0.7, knots=0, checks=0.08, seed=2)
r    = tile_random(b.id, seed=3).value
sun  = fbm(freq=4, octaves=7, gain=0.65, seed=4).smoothstep(0.62 - 0.35 * bleach, 0.85)
warm = ramp(w.grain, [(0, "#7a5230"), (0.5, "#a57746"), (1, "#c49a63")]) * (0.85 + 0.25 * r)
grey = ramp(w.grain, [(0, "#756b5f"), (0.5, "#9a9084"), (1, "#b9b0a3")])
rubber = mix("#1b1b1c", "#2d2d2d", fbm(freq=90, octaves=4, gain=0.8, seed=5))
material(relief=0.0025, tile_size=0.9, base=surface(albedo=mix(mix(warm, grey, sun * 0.85), rubber, b.gap), roughness=mix(0.72 + 0.12 * sun, 0.6, b.gap), height=mix(0.7 * b.height + 0.3 * w.height, 0.62, b.gap)))
