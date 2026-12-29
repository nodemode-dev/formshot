# Cracked grey mud, 1.5 m across: dry crust split into plates
curl  = 0.4        # how far the plates curl up
k    = fractures(mode="network", scale=7, width=0.013, width_var=0.5, wiggle=0.4, branches=0.5, rough=0.4, seed=1)
r, q = tile_random(k.id, seed=2).value, tile_random(k.id, seed=3).value
d    = fine_detail(id=k.id, size=0.03, specks=0.4, pits=0.35, cracks=0.4, seed=4)
gap  = k.depth.smoothstep(0.1, 0.45)
col  = ramp(r, [(0.0, "#8b857b"), (0.33, "#9b958b"), (0.67, "#7b756c"), (1.0, "#aba59b")]) * (0.5 + d.tone)
col  = mix(col, "#7b756c" * 0.4, gap)
material(relief=0.026, tile_size=1.5, base=surface(albedo=col, roughness=0.93, height=0.45 + 0.12 * q + curl * 0.5 * (0.05 - k.dist).smoothstep(0, 0.05) * (1 - gap) - 0.5 * k.depth + 0.08 * d.height))
