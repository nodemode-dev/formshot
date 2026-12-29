# Sprayed concrete, 1.5 m across: lumpy shot concrete on a tunnel wall
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
lump = fbm(freq=16, octaves=7, gain=0.66, seed=4)
blob = scatter(count=900, size=0.022, scale=(0.3, 1), softness=1, rough=0.8, seed=5)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#726f6a"), (0.33, "#807d77"), (0.67, "#8f8c86"), (1.0, "#9e9b95")]) * (0.75 + 0.5 * d.tone)
coat = coat * (0.75 + 0.4 * lump)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.035, tile_size=1.5, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=0.5 * lump + 0.35 * blob.height + 0.12 * fine))
