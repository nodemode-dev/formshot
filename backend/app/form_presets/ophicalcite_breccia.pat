# Verde antico, 1 m across: broken bits of dark green serpentine, grass green stone and white marble welded in a light green cement

white = 0.35       # share of white marble pieces
k = aggregate(size=0.19, smallest=0.012, amount=0.85, large=0.55, proud=0, angular=1, rough=0.35, seed=1131)
own, two = tile_random(k.id, seed=1132).value, tile_random(k.id, seed=1133).value
cloud = fbm(freq=10, octaves=7, gain=0.65, seed=1134)
net = fractures(mode="network", scale=14, width=0.0022, wiggle=0.7, branches=0.9, rough=0.3, seed=1135).depth
d = fine_detail(size=0.02, specks=0.4, pits=0.05, seed=1136)
green = ramp(own, [(0, "#1f3329"), (0.4, "#2f5340"), (0.65, "#4b7a57"), (0.85, "#24282a"), (1, "#6f9a72")]) * (0.7 + 0.6 * cloud)
green = mix(green, "#b7d0b4", 0.75 * net)
marble = mix("#d9dcd2", "#efeee6", cloud)
piece = mix(green, marble, two < 0.55 * white)
bed = mix("#5f8a68", "#a8c3a2", cloud.smoothstep(0.35, 0.65))
stone = mix(bed, piece, k.stone) * (0.68 + 0.64 * d.tone)
material(relief=0.0005, tile_size=1, base=surface(albedo=stone, roughness=0.11 + 0.1 * d.tone, height=0.5 + 0.1 * d.height))
