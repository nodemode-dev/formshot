# Fluted concrete, 1.2 m across: smooth round flutes
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
v    = waves(shape="sine", freq=(14, 0))
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#c6c4bd"), (0.33, "#d2d0c9"), (0.67, "#dcdad4"), (1.0, "#e6e4de")]) * (0.75 + 0.5 * d.tone)
coat = coat * (0.8 + 0.22 * v)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.035, tile_size=1.2, base=surface(albedo=coat, roughness=0.78 + 0.08 * d.tone, height=0.85 * (1 - (1 - v).pow(2)) + 0.05 * fine))
