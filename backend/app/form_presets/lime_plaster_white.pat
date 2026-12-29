# Lime plaster, 1.2 m across: brushed on by hand in crossing strokes, hairline cracks
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=12)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=13)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=14)
arc  = scratches(count=420, bundle_size=9, bundle_width=0.06, length=(0.12, 0.35), width=0.003, angle_spread=70, curve=0.2, profile="round", seed=15)
crk  = fractures(mode="network", scale=5, width=0.0012, wiggle=0.6, branches=0.6, seed=16).depth
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#cfcabd"), (0.33, "#dcd8cc"), (0.67, "#e8e4d9"), (1.0, "#f0ede4")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, "#6b6052", crk.smoothstep(0.3, 0.7) * age)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.004, tile_size=1.2, base=surface(albedo=coat, roughness=0.82 + 0.08 * d.tone, height=0.3 * soft + 0.4 * arc + 0.12 * fine - 0.2 * crk))
