# Metallic car paint, 30 cm across: coarse aluminium flakes under deep lacquer
soil = 0.25        # grime and handling
soft = fbm(freq=4, octaves=8, gain=0.66, seed=29)
mark = (soft - 0.8 + 0.5 * soil).smoothstep(0, 0.2)
w    = worley(scale=120, bend=0.8, seed=30)
r    = tile_random(w.id, seed=31).value
x    = scratches(count=500, length=(0.005, 0.03), width=0.0005, angle_spread=180, curve=0.7, seed=32)
col  = mix("#9ca0a4", "#d0d3d6", (0.75 * r + 0.25 * soft).clamp())
col  = mix(col, col * 0.75, mark)
material(relief=0.0004, tile_size=0.3, base=surface(albedo=col, roughness=(0.08 + 0.08 * r + 0.15 * mark + 0.1 * x).clamp(), height=0.6 + 0.1 * soft - 0.1 * x))
