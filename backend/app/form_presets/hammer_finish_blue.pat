# Hammer-finish paint, 12 cm across: pooled dimples with pale rims
soil = 0.25        # grime and handling
soft = fbm(freq=4, octaves=8, gain=0.66, seed=1)
mark = (soft - 0.8 + 0.5 * soil).smoothstep(0, 0.2)
w    = worley(scale=26, bend=0.75, seed=2)
dip  = w.border.smoothstep(0, 0.35)
r    = tile_random(w.id, seed=3).value
col  = mix("#6386ab", "#2f4f74", dip * (0.75 + 0.25 * r))
col  = mix(col, col * 0.75, mark)
material(relief=0.0011, tile_size=0.12, base=surface(albedo=col, roughness=(0.2 + 0.08 * r + 0.2 * mark).clamp(), height=1 - 0.7 * dip))
