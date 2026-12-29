# Bark-finish render, 1.2 m across: grooves rolled round and round by the float
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=21)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=22)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=23)
gro  = scratches(count=1100, length=(0.03, 0.1), width=0.005, angle_spread=180, curve=0.9, profile="round", seed=24)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#818280"), (0.33, "#8f908e"), (0.67, "#9e9f9d"), (1.0, "#adaeac")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, coat * 0.62, gro)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.007, tile_size=1.2, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=0.5 + 0.2 * fine - 0.5 * gro))
