# Pewter, 30 cm across: rough sand-cast skin
rough_ = 0.5    # roughness of the casting
dirt = 0.3         # grime in the hollows and finger marks
w    = worley(scale=80, bend=0.6, seed=1)
a    = fbm(freq=12, octaves=8, gain=0.68, seed=2)
b    = 1 - w.f1.clamp()
v    = scatter(count=160, size=0.005, scale=(0.3, 1), softness=1, seed=3)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#95958f", "#b5b4ae", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, "#86847c", mark * 0.5)
material(relief=0.006, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.42 + 0.2 * a + 0.15 * mark).clamp(), height=0.55 * a + rough_ * 0.5 * b - 0.3 * v))
