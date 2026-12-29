# Metallic car paint, 30 cm across: copper flakes drifting in cloudy lacquer
soil = 0.25        # grime and handling
soft = fbm(freq=4, octaves=8, gain=0.66, seed=30)
mark = (soft - 0.8 + 0.5 * soil).smoothstep(0, 0.2)
w    = worley(scale=250, bend=0.6, seed=31)
r    = tile_random(w.id, seed=32).value
x    = scratches(count=500, length=(0.005, 0.03), width=0.0005, angle_spread=180, curve=0.7, seed=33)
col  = mix("#7a3d1f", "#c47a4a", (0.35 * r + 1.1 * warp(fbm(freq=4, octaves=6, gain=0.55, seed=71), amount=0.1, freq=3, octaves=2, seed=72) - 0.2).clamp())
col  = mix(col, col * 0.75, mark)
material(relief=0.0004, tile_size=0.3, base=surface(albedo=col, roughness=(0.08 + 0.08 * r + 0.15 * mark + 0.1 * x).clamp(), height=0.6 + 0.1 * soft - 0.1 * x))
