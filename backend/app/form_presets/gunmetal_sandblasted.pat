# Gunmetal, 12 cm across: even matt grain from blasting
grain = 0.5     # coarseness of the blasting
dirt = 0.3         # grime in the hollows and finger marks
a    = worley(scale=150, bend=0.5, seed=1).f1
b    = fbm(freq=110, octaves=4, gain=0.95, seed=2)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#878a90", "#a2a6ac", (0.5 * a + 0.5 * b).clamp())
col  = mix(col, "#86827d", mark * 0.5)
material(relief=0.0022, tile_size=0.12, base=surface(albedo=col, metallic=1, roughness=(0.46 + 0.16 * b + 0.15 * mark).clamp(), height=0.3 + grain * (0.7 * a + 0.4 * b)))
