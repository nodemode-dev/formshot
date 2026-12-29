# Encaustic, 30 cm across: layers of pigmented beeswax fused with a torch, milky depth, scraped lines filled with dark oil, pits and soft drips
depth_ = 0.5       # cloudiness of the wax
a    = warp(fbm(freq=3, octaves=5, gain=0.5, seed=1761), amount=0.12, freq=3, octaves=2, seed=1762)
b    = warp(fbm(freq=4, octaves=5, gain=0.5, seed=1763), amount=0.12, freq=3, octaves=2, seed=1764)
lump = warp(aniso_noise(scale=(18, 7), octaves=3, gain=0.5, seed=1765), amount=0.06, freq=5, octaves=2, seed=1766)
pit  = scatter(count=700, size=0.005, scale=(0.2, 1), softness=1, rough=0.3, seed=1767).height
sc   = scratches(count=46, length=(0.1, 0.45), width=0.004, angle=75, angle_spread=50, curve=0.3, profile="round", breakup=0.3, seed=1768)
cx   = scratches(count=700, length=(0.01, 0.06), width=0.001, angle_spread=360, seed=1769)
col  = ramp(a, [(0.25, "#a84a2c"), (0.42, "#d8894a"), (0.52, "#ecd3a0"), (0.66, "#8fae9c"), (0.8, "#4a7a84")])
col  = mix(col, "#ecdfbe", (b - 0.4).smoothstep(0, 0.25) * (0.25 + 0.7 * depth_))
col  = mix(col, "#33261f", max(sc.smoothstep(0.15, 0.4) * 0.9, pit.smoothstep(0.3, 0.7) * 0.6))
material(relief=0.008, tile_size=0.3, base=surface(albedo=mix(col, "#efe6cf", lump.smoothstep(0.6, 0.8) * 0.3), roughness=0.24 + 0.1 * lump + 0.14 * cx + 0.25 * sc, height=0.5 + 0.35 * lump + 0.2 * b - 0.2 * pit - 0.25 * sc - 0.02 * cx))
