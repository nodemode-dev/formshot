# Pigmented concrete, 3 m across: marbled where two batches of pigment met, blow holes
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=18)
soft = warp(fbm(freq=3, octaves=6, gain=0.55, mode="ridged", seed=19), amount=0.3, freq=3, octaves=4, seed=33)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=20)
k    = cast_concrete(holes=0.5, ties=[(0.5, 0.5)], repeat=(1, 1), tie_size=0.0101, joints=0, seed=21)
coat = ramp((0.75 * soft.smoothstep(0.3, 0.7) + 0.25 * k.tone).clamp(), [(0.0, "#ac8176"), (0.33, "#b98f83"), (0.67, "#c59d91"), (1.0, "#d1aba0")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, "#2f2d2a", k.holes * 0.75)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.006, tile_size=3, base=surface(albedo=coat, roughness=0.84 + 0.08 * d.tone, height=k.height + 0.03 * fine))
