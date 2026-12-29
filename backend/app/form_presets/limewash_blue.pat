# Limewash, 1.5 m across: thin coats of Mediterranean blue brushed crosswise, chalky, older white grinning through
coats = 0.55       # how well the blue covers
a    = scratches(count=520, bundle_size=8, bundle_width=0.03, length=(0.08, 0.3), width=0.003, angle=35, angle_spread=30, curve=0.3, profile="round", seed=1)
b    = scratches(count=520, bundle_size=8, bundle_width=0.03, length=(0.08, 0.3), width=0.003, angle=125, angle_spread=30, curve=0.3, profile="round", seed=2)
cloud = fbm(freq=4, octaves=9, gain=0.67, seed=3)
wall = fbm(freq=9, octaves=6, gain=0.58, seed=4)
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, cracks=0.2, seed=5)
thin = (0.6 * cloud + 0.2 * (1 - a) + 0.2 * (1 - b)).smoothstep(0.35 + 0.3 * coats, 0.85)
blue = ramp(0.5 * cloud + 0.25 * a + 0.25 * b, [(0.1, "#2f62a0"), (0.4, "#4f86c0"), (0.8, "#86b1d9")]) * (0.7 + 0.6 * d.tone)
k    = peel_off(height=wall, amount=0.05, size=0.04, rough=0.7, seed=6)
col  = mix(mix(blue, "#dfe3e1", thin * 0.75), mix("#c9bfa9", "#e4dccb", d.tone), k.gone)
material(relief=0.006, tile_size=1.5, base=surface(albedo=col, roughness=0.94, height=0.55 * wall + 0.06 * a + 0.06 * b + 0.05 * k.height + 0.06 * d.height))
