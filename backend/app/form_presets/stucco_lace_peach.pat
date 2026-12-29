# Lace stucco, 1.2 m across: long torn islands dragged one way over a rough coat
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=20)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=21)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=22)
bas  = aniso_noise(scale=(6, 20), octaves=6, gain=0.62, seed=23)
flat = bas.smoothstep(0.48, 0.56)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#cf9d79"), (0.33, "#dcae8c"), (0.67, "#e6bfa1"), (1.0, "#efd0b6")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat * 0.9, coat * 1.05, flat)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.009, tile_size=1.2, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=0.45 * bas * (1 - flat) + flat * 0.42 + 0.12 * fine * (1 - 0.7 * flat)))
