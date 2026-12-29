# Soft silicone mat, 15 cm across: raised hexagon pads in mint, matt and faintly translucent, lint stuck to it
lint = 0.4         # lint and dust
h    = hex(count=(9, 10), gap=0.02, bevel=0.012, seed=1)
r    = tile_random(h.id, seed=2).value
soft = fbm(freq=5, octaves=5, gain=0.55, seed=3)
fine = fbm(freq=90, octaves=3, gain=0.8, seed=4)
hair = scratches(count=int(90 * lint), length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=1.0, seed=5)
dust = (white_noise(cells=512, seed=6) - 0.985 + 0.01 * lint).smoothstep(0, 0.003) * soft.smoothstep(0.4, 0.6)
col  = mix("#6fb79c", "#a7dcc6", 0.55 * h.height + 0.25 * soft + 0.2 * fine)
material(relief=0.018, tile_size=0.15, base=surface(albedo=mix(col, "#eef1ec", max(hair * 0.7, dust * 0.7)), roughness=0.5 + 0.12 * fine, height=0.9 * h.height + 0.05 * soft + 0.03 * r + 0.02 * hair))
