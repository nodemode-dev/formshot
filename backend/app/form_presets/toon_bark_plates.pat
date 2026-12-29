# Toon tree bark, 1.2 m across: long fat plates of bark twisting upward in chocolate brown, light carved edges, deep dark furrows
twist = 0.5        # how much the plates sway
sway = vec2(fbm(freq=3, octaves=2, gain=0.4, seed=331) - 0.5, 0 * fbm(freq=2, seed=332))
w    = worley(scale=8, stretch=3, jitter=0.9, bend=0.25, seed=333)
e    = warp(w.border, by=sway, amount=0.3 * twist)
rr   = warp(tile_random(w.id, seed=334).value, by=sway, amount=0.3 * twist)
fib  = warp(aniso_noise(scale=(44, 5), octaves=2, gain=0.5, seed=335), by=sway, amount=0.3 * twist)
face = e.smoothstep(0.04, 0.1)
rim  = face * (1 - e.smoothstep(0.12, 0.2))
cut  = fib.smoothstep(0.38, 0.3) * e.smoothstep(0.12, 0.25)
col  = mix("#6d4630", "#96643e", rr)
col  = mix(col * 0.85, col * 1.15, fib.smoothstep(0.52, 0.58))
col  = mix(mix(col, "#c89058", rim * 0.7), "#4d2f22", cut * 0.75)
material(relief=0.06, tile_size=1.2, base=surface(albedo=mix("#33211c", col, face), roughness=0.85 + 0.05 * fib, height=0.75 * e.smoothstep(0.02, 0.3).pow(0.6) + 0.2 * rr * face - 0.14 * cut))
