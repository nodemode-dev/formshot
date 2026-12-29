# Broken-piece mosaic, 50 cm across: slim shards of broken glass in blues and greens
joint = 0.4        # width of the joints
w    = worley(scale=12, stretch=3, along="x", bend=0, seed=28)
r, q = tile_random(w.id, seed=29).value, tile_random(w.id, seed=30).value
face = w.border.smoothstep(0.03 + 0.12 * joint, 0.08 + 0.16 * joint)
wav  = fbm(freq=14, octaves=4, gain=0.5, seed=31)
gr   = fbm(freq=110, octaves=5, gain=0.9, seed=32)
col  = ramp(r, [(0.0, "#173f6b"), (0.33, "#2a7a9a"), (0.67, "#5fb3a8"), (1.0, "#cfe6de")], interpolation="constant") * (0.85 + 0.3 * wav)
material(relief=0.006, tile_size=0.5, base=surface(albedo=mix(mix("#8a857b", "#b3ada1", gr), col, face), roughness=mix(0.92, 0.1 + 0.08 * wav, face), height=0.75 * face + 0.14 * q * face + 0.05 * wav * face + 0.05 * gr * (1 - face)))
