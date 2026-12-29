# Oiled soapstone, 1.2 m across: charcoal green with drifting talc clouds, few white threads, knife marks and finger wear
oil  = 0.6         # how dark the oil has made it
cloud = warp(fbm(freq=3, octaves=9, gain=0.62, seed=1), amount=0.08, freq=3, octaves=5, seed=2)
thread = fractures(mode="lines", count=5, angle=20, angle_spread=60, strands=2, width=0.0022, width_var=0.9, wiggle=0.7, branches=0.6, reach=0.12, seed=3).depth
knife = scratches(count=140, length=(0.03, 0.2), width=0.0008, angle_spread=180, breakup=0.3, seed=4)
d    = fine_detail(size=0.02, specks=0.35, pits=0.1, seed=5)
stone = ramp(cloud, [(0.25, "#2f3735"), (0.5, "#465250"), (0.75, "#6d7a76")]) * (1.15 - 0.45 * oil) * (0.6 + 0.8 * d.tone)
stone = mix(stone, "#c7d0c8", max(thread.smoothstep(0.1, 0.6) * 0.75, knife * 0.3))
material(relief=0.0012, tile_size=1.2, base=surface(albedo=stone, roughness=0.36 + 0.14 * d.tone + 0.12 * cloud + 0.12 * knife, height=0.6 + 0.14 * d.height - 0.25 * knife - 0.05 * thread))
