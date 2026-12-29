# Broken-piece mosaic, 50 cm across: broken glass pieces in amber, red and brown
joint = 0.4        # width of the joints
w    = worley(scale=13, bend=0, seed=1)
r, q = tile_random(w.id, seed=2).value, tile_random(w.id, seed=3).value
face = w.border.smoothstep(0.03 + 0.12 * joint, 0.08 + 0.16 * joint)
wav  = fbm(freq=14, octaves=4, gain=0.5, seed=4)
gr   = fbm(freq=110, octaves=5, gain=0.9, seed=5)
col  = ramp(r, [(0.0, "#5a2a1a"), (0.33, "#a8442a"), (0.67, "#d98a35"), (1.0, "#ecd08a")], interpolation="constant") * (0.85 + 0.3 * wav)
material(relief=0.006, tile_size=0.5, base=surface(albedo=mix(mix("#8a857b", "#b3ada1", gr), col, face), roughness=mix(0.92, 0.1 + 0.08 * wav, face), height=0.75 * face + 0.14 * q * face + 0.05 * wav * face + 0.05 * gr * (1 - face)))
