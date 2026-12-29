# Power-floated screed, 2 m across: burnished swirls of the float
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
arc  = scratches(count=700, bundle_size=6, bundle_width=0.03, length=(0.08, 0.3), width=0.002, angle_spread=180, curve=1.0, profile="round", seed=4)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#7d7c77"), (0.33, "#8a8984"), (0.67, "#97968f"), (1.0, "#a4a39c")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, coat * 0.8, arc * 0.5)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.002, tile_size=2, base=surface(albedo=coat, roughness=0.42 + 0.08 * d.tone, height=0.5 * soft + 0.1 * arc + 0.06 * fine))
