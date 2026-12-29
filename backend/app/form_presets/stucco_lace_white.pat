# Lace stucco, 1.2 m across: small flat islands close together over a rough coat
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=19)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=20)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=21)
bas  = fbm(freq=24, octaves=5, gain=0.55, seed=22)
flat = bas.smoothstep(0.44, 0.5)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#cdc9bd"), (0.33, "#dad6cb"), (0.67, "#e6e2d8"), (1.0, "#efece4")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat * 0.9, coat * 1.05, flat)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.009, tile_size=1.2, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=0.45 * bas * (1 - flat) + flat * 0.42 + 0.12 * fine * (1 - 0.7 * flat)))
