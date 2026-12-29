# Silver, 80 cm across: rolled in long lazy swells
ripple = 0.5    # depth of the ripples
dirt = 0.3         # grime in the hollows and finger marks
a    = warp(waves(shape="sine", freq=(1, 4)), by=vec2(fbm(freq=3, octaves=1, seed=131) - 0.5, fbm(freq=3, octaves=1, seed=132) - 0.5), amount=0.2)
b    = aniso_noise(scale=(4, 300), octaves=3, gain=0.8, seed=133)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#c6c5c1", "#ecebe7", (0.6 + 0.2 * a + 0.2 * b).clamp())
col  = mix(col, "#9a938a", mark * 0.5)
material(relief=0.03, tile_size=0.8, base=surface(albedo=col, metallic=1, roughness=(0.06 + 0.05 * b + 0.15 * mark).clamp(), height=ripple * a * 1.4 + 0.002 * b))
