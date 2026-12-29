# Hammer-finish paint, 12 cm across: large shallow pools with pale rims
soil = 0.25        # grime and handling
soft = fbm(freq=4, octaves=8, gain=0.66, seed=31)
mark = (soft - 0.8 + 0.5 * soil).smoothstep(0, 0.2)
w    = worley(scale=13, bend=0.95, seed=32)
dip  = w.border.smoothstep(0, 0.35)
r    = tile_random(w.id, seed=33).value
col  = mix("#8f9498", "#565a5e", dip * (0.75 + 0.25 * r))
col  = mix(col, col * 0.75, mark)
material(relief=0.0011, tile_size=0.12, base=surface(albedo=col, roughness=(0.2 + 0.08 * r + 0.2 * mark).clamp(), height=1 - 0.7 * dip))
