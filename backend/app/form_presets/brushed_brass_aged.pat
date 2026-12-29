# Aged brushed brass, 40 cm across: warm hairlines gone brown in clouds, bright again where hands have rubbed
age  = 0.55        # brown tarnish
a    = aniso_noise(scale=(512, 4), octaves=3, gain=0.8, seed=1)
b    = scratches(count=1800, length=(0.1, 0.4), width=0.0009, angle=90, angle_spread=1, seed=2)
cloud = fbm(freq=4, octaves=9, gain=0.68, seed=3)
tar  = (cloud + 0.15 * a - 0.75 + 0.45 * age).smoothstep(0, 0.35)
spot = colonies(size=0.02, amount=0.05, edge=0.7, seed=4)
col  = mix(mix("#c9a254", "#e6c883", 0.6 * a + 0.4 * b), "#9a7340", tar * 0.8)
material(relief=0.0006, tile_size=0.4, base=surface(albedo=mix(col, "#8a6a42", spot.mask * 0.5), metallic=1, roughness=0.24 + 0.12 * a + 0.26 * tar + 0.15 * spot.mask, height=0.6 + 0.25 * a - 0.25 * b))
