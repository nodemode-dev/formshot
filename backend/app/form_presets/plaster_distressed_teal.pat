# Distressed plaster, 1.2 m across: three old colours showing through each other
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
k1   = peel_off(density=soft, amount=0.4, size=0.07, rough=0.7, seed=4)
k2   = peel_off(density=soft, amount=0.18, size=0.07, rough=0.7, seed=4)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#2f6668"), (0.33, "#3f7a7c"), (0.67, "#528d8e"), (1.0, "#669f9f")]) * (0.75 + 0.5 * d.tone)
coat = mix(mix(coat, "#c9a66b" * (0.6 + 0.8 * d.tone), k1.gone), "#d9d3c6" * (0.6 + 0.8 * d.tone), k2.gone)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.004, tile_size=1.2, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=0.4 * soft + 0.12 * k1.height + 0.1 * k2.height + 0.12 * fine))
