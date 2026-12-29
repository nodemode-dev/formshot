# Gold, 30 cm across: lumpy like a river nugget, worn smooth on the highs
rough_ = 0.5    # roughness of the casting
dirt = 0.3         # grime in the hollows and finger marks
a    = warp(fbm(freq=9, octaves=4, gain=0.5, seed=77), amount=0.08, freq=6, octaves=3, seed=78)
b    = worley(scale=16, bend=0.8, seed=79).f1.clamp()
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#dcae58", "#f3d694", (0.7 * a + 0.3 * b).clamp())
col  = mix(col, "#c09a5a", mark * 0.5)
material(relief=0.022, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.18 + 0.2 * (1 - a) + 0.15 * mark).clamp(), height=a + rough_ * 0.6 * b))
