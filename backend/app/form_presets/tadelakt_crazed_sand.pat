# Crazed tadelakt, 40 cm across: waterproof Moroccan lime polished with a stone, cloudy sand to honey, fine craze lines and pebble strokes, soaped sheen
craze = 0.5        # fine cracks filled with soap
polish = 0.6       # sheen
st   = scratches(count=520, bundle_size=3, bundle_width=0.012, length=(0.04, 0.13), width=0.006, angle_spread=180, curve=0.9, profile="round", seed=1251)
cl   = warp(fbm(freq=3, octaves=8, gain=0.62, seed=1252), amount=0.07, freq=3, octaves=4, seed=1253)
c1   = fractures(mode="network", scale=7, width=0.0042, width_var=0.8, wiggle=0.5, branches=0.7, rough=0.3, seed=1254).depth
c2   = fractures(mode="network", scale=17, width=0.0025, wiggle=0.4, branches=0.3, rough=0.2, seed=1255).depth * cl.smoothstep(0.45, 0.65)
d    = fine_detail(size=0.03, specks=0.2, pits=0.15, seed=1256)
wall = ramp(cl, [(0.25, "#b09a7c"), (0.45, "#c6b294"), (0.6, "#d6c7ac"), (0.78, "#e6dac4")]) * (0.75 + 0.5 * d.tone) * (1 - 0.07 * st)
wall = mix(wall, "#5e4630", (1.6 * craze * max(c1, 0.8 * c2)).clamp(0, 0.85))
material(relief=0.004, tile_size=0.4, base=surface(albedo=wall, roughness=0.52 - 0.35 * polish * cl.smoothstep(0.2, 0.7) + 0.15 * st + 0.2 * c1, height=0.5 * cl - 0.12 * st - 0.35 * craze * c1 + 0.05 * d.height))
