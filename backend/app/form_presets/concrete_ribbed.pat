# Ribbed concrete, 1.2 m across: broad upright ribs with broken edges
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=22)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=23)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=24)
v    = waves(shape="triangle", freq=(13, 0))
brk  = fbm(freq=16, octaves=7, gain=0.7, seed=25)
rib  = (v + 0.5 * (brk - 0.5)).smoothstep(0.42, 0.55)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#8c8a85"), (0.33, "#9a9892"), (0.67, "#a7a59f"), (1.0, "#b4b2ab")]) * (0.75 + 0.5 * d.tone)
coat = coat * (0.7 + 0.35 * rib)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.022, tile_size=1.2, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=0.75 * rib + 0.12 * fine + 0.12 * brk * rib))
