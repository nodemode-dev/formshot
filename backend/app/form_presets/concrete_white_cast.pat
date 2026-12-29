# White concrete, 3 m across: small blow holes in clusters
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=16)
soft = fbm(freq=3, octaves=5, gain=0.5, seed=17)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=18)
k    = cast_concrete(holes=0.35, ties=[(0.5, 0.5)], repeat=(1, 1), tie_size=0.0101, joints=0, seed=19)
coat = ramp((0.75 * soft.smoothstep(0.3, 0.7) + 0.25 * k.tone).clamp(), [(0.0, "#c3c1ba"), (0.33, "#cfcdc6"), (0.67, "#dad8d2"), (1.0, "#e4e2dc")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, "#2f2d2a", k.holes * 0.75)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.006, tile_size=3, base=surface(albedo=coat, roughness=0.84 + 0.08 * d.tone, height=k.height + 0.03 * fine))
