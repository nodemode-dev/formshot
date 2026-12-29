# Silver, 30 cm across: soft pebbled skin of a lost-wax casting
rough_ = 0.5    # roughness of the casting
dirt = 0.3         # grime in the hollows and finger marks
w    = worley(scale=34, bend=0.8, seed=71)
a    = fbm(freq=22, octaves=5, gain=0.55, seed=72)
b    = (1 - w.f1.clamp()).pow(0.6)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#c6c5c1", "#ecebe7", (0.5 * a + 0.5 * b).clamp())
col  = mix(col, "#9a938a", mark * 0.5)
material(relief=0.004, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.2 * a + 0.15 * mark).clamp(), height=0.3 * a + rough_ * 0.7 * b))
