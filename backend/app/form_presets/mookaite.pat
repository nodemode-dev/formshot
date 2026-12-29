# Mookaite, 15 cm across: big plain fields of mustard, plum, cream and brick with sharp shorelines and fine tide marks along them

tide = 0.5         # tide lines along the borders
hill = warp(fbm(freq=1, octaves=4, gain=0.42, seed=2261), amount=0.1, freq=3, octaves=2, seed=2262).auto_levels()
second = warp(fbm(freq=1, octaves=4, gain=0.42, seed=2263), amount=0.1, freq=3, octaves=2, seed=2264).auto_levels()
d = fine_detail(size=0.02, specks=0.35, pits=0.05, seed=2265)
mottle = fbm(freq=14, octaves=7, gain=0.65, seed=2266)
v = hill + 0.03 * (mottle - 0.5)
s = second + 0.05 * (mottle - 0.5)
field = ramp(v, [(0, "#6b2338"), (0.3, "#c08a24"), (0.52, "#e9d9b6"), (0.7, "#9c3b2e"), (0.84, "#d9a53c")], interpolation="constant")
other = ramp(s, [(0, "#e6d3b0"), (0.36, "#8a3448"), (0.62, "#cf9a34")], interpolation="constant")
pick_ = s > 0.62
line = 0.5 + 0.5 * sin(6.2832 * v * 26)
near = max((0.05 - abs(v - 0.3)).clamp(), (0.05 - abs(v - 0.52)).clamp(), (0.05 - abs(v - 0.7)).clamp()) * 20
stone = mix(field, other, pick_) * (0.88 + 0.3 * (mottle - 0.4))
stone = mix(stone, "#4a1f22", tide * 0.7 * line.smoothstep(0.6, 0.95) * near * (1 - pick_)) * (0.78 + 0.44 * d.tone)
material(relief=0.0004, tile_size=0.15, base=surface(albedo=stone, roughness=0.1 + 0.08 * d.tone, height=0.5 + 0.06 * d.height))
