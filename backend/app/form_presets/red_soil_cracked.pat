# Cracked red soil, 1.5 m across: dry crust split into large plates and small ones inside
curl  = 0.4        # how far the plates curl up
k    = fractures(mode="network", scale=4, width=0.018, width_var=0.5, wiggle=0.4, branches=0.5, rough=0.4, seed=16)
r, q = tile_random(k.id, seed=17).value, tile_random(k.id, seed=18).value
d    = fine_detail(id=k.id, size=0.03, specks=0.4, pits=0.35, cracks=0.4, seed=19)
gap  = k.depth.smoothstep(0.1, 0.45)
col  = ramp(r, [(0.0, "#9a4b2c"), (0.33, "#ab5b39"), (0.67, "#883e23"), (1.0, "#bc6e4b")]) * (0.5 + d.tone)
col  = mix(col, "#883e23" * 0.4, gap)
material(relief=0.026, tile_size=1.5, base=surface(albedo=col, roughness=0.93, height=0.45 + 0.12 * q + curl * 0.5 * (0.05 - k.dist).smoothstep(0, 0.05) * (1 - gap) - 0.5 * k.depth - 0.22 * fractures(mode="network", scale=15, width=0.005, wiggle=0.3, branches=0.4, seed=61).depth + 0.08 * d.height))
