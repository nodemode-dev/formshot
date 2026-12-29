# Tumbled brick wall, 95 cm across: reclaimed look, corners knocked round, dusty rose, sand and smoke tones in wide sandy joints
dust = 0.5         # dust and weather
b    = bricks(id=None, size=0.08333, joint=0.014, variety=0.9, chips=0.8, pits=0.2, recess=0.45, hollow=0.6, smear=0.25, aged=0.25, count=(4, 12), bond="wild", worn=1, seed=451)
own  = tile_random(b.piece, seed=452)
clay = ramp(own, [(0, "#9b7361"), (0.2, "#b28d78"), (0.4, "#865e4f"), (0.6, "#c1a78f"), (0.8, "#7b6b61"), (1, "#a47f65")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#c8baa1" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.55 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=456).levels(0.42, 0.78) * dust
wall = wall * mix("#ffffff", "#cfc6b4", soot)
material(relief=0.08333, tile_size=0.95, base=surface(albedo=wall, roughness=mix(0.92, 0.85, b.brick), height=b.height))
