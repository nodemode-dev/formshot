# Gypsum skim, 1.2 m across: fresh grey skim with long level trowel lines
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=13)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=14)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=15)
arc  = scratches(count=300, bundle_size=4, bundle_width=0.03, length=(0.2, 0.5), width=0.0025, angle_spread=9, curve=0.05, profile="round", seed=16)
crk  = fractures(mode="network", scale=5, width=0.0012, wiggle=0.6, branches=0.6, seed=17).depth
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#acaaa4"), (0.33, "#b9b7b1"), (0.67, "#c6c4be"), (1.0, "#d2d0ca")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, "#6b6052", crk.smoothstep(0.3, 0.7) * age)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.004, tile_size=1.2, base=surface(albedo=coat, roughness=0.82 + 0.08 * d.tone, height=0.45 * soft + 0.25 * arc + 0.12 * fine - 0.2 * crk))
