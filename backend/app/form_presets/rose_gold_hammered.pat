# Rose gold, 30 cm across: long strokes of a cross-peen hammer
depth = 0.5     # depth of the hammer marks
dirt = 0.3         # grime in the hollows and finger marks
w    = worley(scale=14, stretch=4, along="y", bend=0.2, seed=94)
r    = tile_random(w.id, seed=95).value
a    = w.f1.pow(1.6)
b    = aniso_noise(scale=(200, 8), octaves=3, gain=0.8, seed=96)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#d3a08c", "#eec4b2", (0.4 * a + 0.3 * b + 0.3 * r).clamp())
col  = mix(col, "#ac8172", mark * 0.5)
material(relief=0.008, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.2 + 0.1 * a + 0.08 * b + 0.15 * mark).clamp(), height=0.5 + 0.9 * depth * a.clamp() + 0.06 * r))
