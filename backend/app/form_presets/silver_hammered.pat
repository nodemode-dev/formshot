# Silver, 30 cm across: planished all over with small close marks
depth = 0.5     # depth of the hammer marks
dirt = 0.3         # grime in the hollows and finger marks
w    = worley(scale=30, bend=0.1, seed=91)
r    = tile_random(w.id, seed=92).value
a    = w.f1.pow(1.8)
b    = fbm(freq=8, octaves=6, gain=0.64, seed=93)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#c6c5c1", "#ecebe7", (0.4 * a + 0.3 * b + 0.3 * r).clamp())
col  = mix(col, "#9a938a", mark * 0.5)
material(relief=0.004, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.2 + 0.1 * a + 0.08 * b + 0.15 * mark).clamp(), height=0.5 + 0.9 * depth * a.clamp() + 0.06 * r))
