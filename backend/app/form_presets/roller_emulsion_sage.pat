# Rolled wall paint, 30 cm across: the fine stipple a roller leaves
soil = 0.25        # grime and handling
soft = fbm(freq=4, octaves=8, gain=0.66, seed=1)
mark = (soft - 0.8 + 0.5 * soil).smoothstep(0, 0.2)
a    = fbm(freq=70, octaves=4, gain=0.6, seed=2)
b    = worley(scale=100, bend=0.6, seed=3).f1
col  = mix("#a3ad94", "#b4bda6", (0.5 * a + 0.5 * soft).clamp())
col  = mix(col, col * 0.75, mark)
material(relief=0.0014, tile_size=0.3, base=surface(albedo=col, roughness=(0.62 + 0.1 * a - 0.1 * mark).clamp(), height=0.6 * a + 0.3 * (1 - b) + 0.1 * soft))
