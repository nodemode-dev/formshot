# Nickel, 30 cm across: etched with small leaves packed close
etch = 0.5      # depth of the etching
dirt = 0.3         # grime in the hollows and finger marks
v    = scatter(count=1100, shape="leaf", size=0.034, scale=(0.6, 1), profile="flat", seed=114)
r    = tile_random(v.id, seed=112).value
m    = v.height.smoothstep(0.1, 0.3)
a    = fbm(freq=120, octaves=3, gain=0.9, seed=113)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#b3aea3", "#d6d1c6", (0.5 * m * r + 0.3 * a + 0.3 * (1 - m)).clamp())
col  = mix(col, "#96907f", mark * 0.5)
material(relief=0.0012, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.12 + 0.32 * m + 0.08 * a + 0.1 * r * m + 0.15 * mark).clamp(), height=0.6 - etch * m * (0.5 + 0.2 * r) + 0.04 * a))
