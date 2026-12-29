# Pewter, 30 cm across: broad flat facets meeting in soft ridges
depth = 0.5     # depth of the hammer marks
dirt = 0.3         # grime in the hollows and finger marks
w    = worley(scale=7, bend=0.05, seed=97)
r    = tile_random(w.id, seed=98).value
a    = (1 - w.border.smoothstep(0, 0.16)).blur(0.004)
b    = fbm(freq=70, octaves=4, gain=0.85, seed=99)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#95958f", "#b5b4ae", (0.4 * a + 0.3 * b + 0.3 * r).clamp())
col  = mix(col, "#86847c", mark * 0.5)
material(relief=0.006, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.2 + 0.1 * a + 0.08 * b + 0.15 * mark).clamp(), height=0.5 + 0.9 * depth * a.clamp() + 0.06 * r))
