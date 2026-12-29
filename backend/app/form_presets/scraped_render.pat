# Scraped render, 50 cm across: thick lime render scored with a nail board when half set, every torn-out grain leaves a hole, greenish grey
torn = 0.5         # how many grains are torn out
grime = 0.3        # weather
g    = aggregate(size=0.016, smallest=0.003, amount=0.85, large=0.35, proud=0.35, angular=0.6, seed=1221)
pit  = scatter(count=int(500 + 2200 * torn), size=0.0075, scale=(0.25, 1), outline="natural", profile="dome", seed=1222)
drag = scratches(count=900, bundle_size=5, bundle_width=0.02, length=(0.02, 0.07), width=0.0022, angle_spread=180, curve=0.8, profile="round", seed=1223)
d    = fine_detail(size=0.02, specks=0.6, pits=0.4, seed=1224)
soft = fbm(freq=3, octaves=9, gain=0.66, seed=1225)
wall = mix("#a5a38f", "#c2bfaa", soft) * (0.5 + d.tone)
wall = mix(wall, ramp(tile_random(g.id, seed=1226).value, ["#8b8674", "#c9c5b4", "#dcd8ca", "#77705f"]) * (0.6 + 0.8 * d.tone), 0.5 * g.stone)
wall = mix(wall, "#6c6858", max(0.55 * pit.height, 0.25 * drag))
wall = wall * mix("#ffffff", "#a5a08e", grime * soft.smoothstep(0.45, 0.8))
material(relief=0.014, tile_size=0.5, base=surface(albedo=wall, roughness=0.92, height=0.5 * g.height - 0.45 * pit.height - 0.16 * drag + 0.12 * d.height))
