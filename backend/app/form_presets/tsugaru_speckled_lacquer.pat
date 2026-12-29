# Tsugaru lacquer, 12 cm across: layers of coloured lacquer over a dotted ground, rubbed flat so every bump turns into rings of green, yellow and red
coats = 6          # coats of lacquer (4 to 10)
a    = scatter(count=700, size=0.032, scale=(0.3, 1), value=(0.5, 1), profile="dome", softness=1, rough=0.6, outline="natural", seed=787)
b    = fbm(freq=14, octaves=3, gain=0.5, seed=794)
h    = warp(a.height + 0.5 * b, amount=0.01, freq=16, octaves=2, seed=801)
f    = h * coats
who  = ((f - f.fract()) * 0.29 + 0.1).fract()
col  = ramp(who, [(0, "#a8281f"), (0.18, "#2a2624"), (0.36, "#d9a83a"), (0.54, "#3f6b46"), (0.7, "#c5452c"), (0.86, "#5a2a20")], interpolation="constant")
pin  = scatter(count=900, size=0.003, scale=(0.3, 1), profile="flat", rough=0.5, seed=808).height
soft = fbm(freq=4, octaves=5, gain=0.5, seed=815)
hair = scratches(count=300, length=(0.02, 0.1), width=0.0005, angle_spread=180, curve=0.3, seed=822)
material(relief=0.0006, tile_size=0.12, base=surface(albedo=mix(col, "#e3bd58", 0.8 * pin) * (0.92 + 0.16 * soft), metallic=0, roughness=0.06 + 0.12 * hair + 0.03 * soft, height=0.5 + 0.15 * soft - 0.05 * hair))
