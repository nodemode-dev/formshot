# Gold, 30 cm across: long soft waves of fine hair lines
lines = 0.5     # depth of the lines
dirt = 0.3         # grime in the hollows and finger marks
a    = warp(aniso_noise(scale=(3, 90), octaves=4, gain=0.8, seed=25), by=vec2(fbm(freq=3, octaves=2, seed=26) - 0.5, fbm(freq=3, octaves=2, seed=27) - 0.5), amount=0.16)
b    = fbm(freq=110, octaves=3, gain=0.8, seed=28)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#dcae58", "#f3d694", (0.7 * a + 0.3 * b).clamp())
col  = mix(col, "#c09a5a", mark * 0.5)
material(relief=0.0035, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.14 + 0.4 * lines * a + 0.15 * mark).clamp(), height=0.3 + 0.9 * lines * a))
