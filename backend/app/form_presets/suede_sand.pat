# Sand suede, 25 cm across: short nap brushed two ways, finger-drawn dark strokes, greasy at the edges of wear
strokes = 0.6      # brushed marks in the nap
sweep = warp(fbm(freq=5, octaves=5, gain=0.5, seed=1), amount=0.08, freq=4, octaves=3, seed=2)
draw = scratches(count=46, length=(0.1, 0.4), width=0.035, width_var=0.5, angle_spread=120, curve=0.6, profile="round", seed=3)
nap  = fbm(freq=128, octaves=5, gain=1.0, seed=4)
hair = scratches(count=3500, length=(0.004, 0.014), width=0.0009, angle=70, angle_spread=60, seed=5)
lie  = (sweep.smoothstep(0.2, 0.8) + (draw - 0.4) * strokes).clamp().blur(0.006)
col  = mix("#957a57", "#c9ad82", 0.45 * lie + 0.4 * nap + 0.2 * hair)
material(relief=0.0035, tile_size=0.25, base=surface(albedo=col, roughness=0.95 - 0.08 * lie, height=0.4 * nap + 0.25 * hair + 0.25 * lie))
