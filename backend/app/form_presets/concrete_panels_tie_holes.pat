# Concrete panels, 3 m across: big panels with tie holes and fine joints
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
k    = cast_concrete(holes=0.3, ties=[(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)], repeat=(2, 2), tie_size=0.0101, joints=0, seed=4)
t    = tiles(count=(2, 2), gap=0.0025, bevel=0.001, align="edge", height_var=0.1, seed=5)
r    = tile_random(t.id, seed=6).value
coat = ramp((0.5 * soft.smoothstep(0.3, 0.7) + 0.2 * k.tone + 0.3 * r).clamp(), [(0.0, "#93918c"), (0.33, "#a09e99"), (0.67, "#adaba6"), (1.0, "#bab8b3")]) * (0.75 + 0.5 * d.tone)
coat = mix(mix(coat, "#2f2d2a", k.holes * 0.75), "#4a4843", (1 - t.height.smoothstep(0.1, 0.6)) * 0.8)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.008, tile_size=3, base=surface(albedo=coat, roughness=0.84 + 0.08 * d.tone, height=min(k.height, 0.2 + 0.8 * t.height) + 0.03 * fine))
