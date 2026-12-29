# Handmade washi, 25 cm across: long mulberry fibres floating in soft white sheet, flecks of bark, deckled thin spots
fibres_ = 0.6      # visible long fibres
a    = scratches(count=int(900 * fibres_), length=(0.05, 0.2), width=0.0032, width_var=0.5, angle_spread=180, curve=1.0, profile="round", seed=1)
b    = scratches(count=int(1500 * fibres_), length=(0.03, 0.1), width=0.002, angle_spread=180, curve=1.0, seed=2)
bark = scatter(count=90, shape="line", size=0.012, scale=(0.15, 1), aspect=0.1, rough=0.8, seed=3)
soft = fbm(freq=7, octaves=8, gain=0.66, seed=4)
fine = fbm(freq=110, octaves=4, gain=0.95, seed=5)
col  = mix("#c9bfa8", "#e6decb", 0.5 * soft + 0.5 * fine)
col  = mix(mix(mix(col, "#a8987a", b * 0.55), "#fdfaf2", a * 0.85), "#8d7146", bark * 0.75)
material(relief=0.0025, tile_size=0.25, base=surface(albedo=col, roughness=0.87, height=0.45 * soft + 0.25 * a + 0.15 * b + 0.15 * fine + 0.1 * bark))
