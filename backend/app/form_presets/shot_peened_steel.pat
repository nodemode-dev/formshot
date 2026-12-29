# Shot-peened steel, 4 cm across: a skin beaten by round shot, thousands of small dents that overlap with soft bright rims
force = 0.5        # depth of the dents
a    = scatter(count=900, size=0.04, scale=(0.55, 1), value=(0.35, 1), softness=1, evenness=0.3, seed=30)
b    = scatter(count=2200, size=0.024, scale=(0.5, 1), value=(0.3, 1), softness=1, evenness=0.2, seed=37)
dent = a.height + 0.5 * b.height
r    = tile_random(a.id, seed=44).value
fine = fbm(freq=120, octaves=3, gain=0.9, seed=51)
scale_ = 0.25      # grey scale left between the hits
old  = (fbm(freq=6, octaves=8, gain=0.68, seed=58) - 0.7 + 0.4 * scale_).smoothstep(0, 0.1) * (0.7 - dent).smoothstep(0, 0.3)
material(relief=0.012, tile_size=0.04, base=surface(albedo=mix(mix("#a1a4a7", "#d5d7d8", 0.5 * (1.4 - dent) + 0.3 * r + 0.2 * fine), "#807b75", old * 0.7), metallic=1, roughness=0.25 + 0.1 * dent + 0.1 * fine + 0.25 * old, height=1 - force * dent))
