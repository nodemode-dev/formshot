# Rhodonite, 15 cm across: raspberry pink stone crossed by black manganese veins that fork into twigs and pools

black = 0.5        # how much black there is
long_ = fractures(mode="network", scale=4, width=0.012, width_var=0.95, wiggle=0.8, branches=0.9, detail=14, branch_width=0.45, rough=0.5, seed=3081).depth
hair = fractures(mode="network", scale=11, width=0.004, width_var=0.9, wiggle=0.8, branches=0.9, detail=30, rough=0.5, seed=3082).depth
where = fbm(freq=3, octaves=6, gain=0.58, seed=3083)
pool = colonies(density=long_.blur(0.012).smoothstep(0.05, 0.3), size=0.05, amount=0.5 * black, lobes=0.9, edge=1, follow=0.4, seed=3084).mask
d = fine_detail(size=0.02, specks=0.4, pits=0.05, seed=3085)
sugar = worley(scale=60, bend=0.5, seed=3086)
one = tile_random(sugar.id, seed=3087).value
v = 0.6 * where + 0.25 * one + 0.15 * d.tint
pink = ramp(v, [(0.25, "#a8375a"), (0.42, "#cc5c78"), (0.58, "#e08c9c"), (0.75, "#eec0c4")])
ink = max(long_.smoothstep(0.15, 0.4), hair.smoothstep(0.3, 0.7) * where.smoothstep(0.62 - 0.3 * black, 0.72 - 0.3 * black), pool)
stone = mix(pink, mix("#201d1e", "#3d3331", d.tint), 0.95 * ink) * (0.76 + 0.48 * d.tone)
material(relief=0.0004, tile_size=0.15, base=surface(albedo=stone, roughness=0.1 + 0.08 * d.tone + 0.1 * ink, height=0.5 + 0.06 * d.height))
