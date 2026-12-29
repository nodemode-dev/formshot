# Pewter, 30 cm across: cold-shut wrinkles where the melt slowed
rough_ = 0.5    # roughness of the casting
dirt = 0.3         # grime in the hollows and finger marks
a    = warp(fbm(freq=6, octaves=6, gain=0.55, mode="ridged", seed=73), amount=0.12, freq=4, octaves=3, seed=74)
b    = fbm(freq=60, octaves=5, gain=0.85, seed=75)
v    = scatter(count=70, size=0.008, scale=(0.3, 1), softness=1, seed=76)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#95958f", "#b5b4ae", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, "#86847c", mark * 0.5)
material(relief=0.006, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.36 + 0.2 * b + 0.15 * mark).clamp(), height=0.6 * a + rough_ * 0.3 * b - 0.35 * v))
