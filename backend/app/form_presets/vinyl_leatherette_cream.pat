# Cream leatherette, 20 cm across: embossed grain a shade too regular, soft plastic shine, dye rubbed in from jeans
dye  = 0.3         # blue dye transfer
g    = repeat(warp(worley(scale=16, bend=0.35, seed=1).border.smoothstep(0, 0.28), amount=0.03, freq=6, octaves=2, seed=2), count=4)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=3)
crease = scratches(count=18, length=(0.08, 0.3), width=0.006, angle=15, angle_spread=30, curve=0.4, profile="round", seed=4)
fine = fbm(freq=110, octaves=3, gain=0.8, seed=5)
col  = mix("#d3c6ab", "#ebe1cb", 0.6 * g + 0.4 * fine)
col  = mix(mix(col, "#7f8a9d", soft.smoothstep(0.52, 0.75) * dye * 0.7), "#b8a888", (1 - g) * 0.3)
material(relief=0.006, tile_size=0.2, base=surface(albedo=col, roughness=0.4 + 0.12 * fine + 0.1 * (1 - g), height=0.6 * g + 0.25 * soft - 0.35 * crease))
