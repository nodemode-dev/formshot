# Bush-hammered concrete, 1.2 m across: face broken open to show the stones
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
g    = aggregate(size=0.02, smallest=0.004, amount=0.85, proud=0.5, seed=4)
pr   = fbm(freq=50, octaves=3, gain=0.6, seed=5)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#7f7c76"), (0.33, "#8e8b84"), (0.67, "#9d9a93"), (1.0, "#aca9a1")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, coat * 1.25, g.height.smoothstep(0.5, 0.9))
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.01, tile_size=1.2, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=0.7 * g.height + 0.15 * fine + 0.15 * pr))
