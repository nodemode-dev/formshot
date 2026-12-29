# Lime plaster, 1.2 m across: troweled in soft arcs, hairline cracks
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
arc  = scratches(count=300, bundle_size=4, bundle_width=0.03, length=(0.08, 0.3), width=0.004, angle_spread=180, curve=0.8, profile="round", seed=4)
crk  = fractures(mode="network", scale=5, width=0.0012, wiggle=0.6, branches=0.6, seed=5).depth
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#cfcabd"), (0.33, "#dcd8cc"), (0.67, "#e8e4d9"), (1.0, "#f0ede4")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, "#6b6052", crk.smoothstep(0.3, 0.7) * age)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.004, tile_size=1.2, base=surface(albedo=coat, roughness=0.82 + 0.08 * d.tone, height=0.45 * soft + 0.25 * arc + 0.12 * fine - 0.2 * crk))
