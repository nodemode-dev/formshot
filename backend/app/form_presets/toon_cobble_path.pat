# Toon cobbles, 1.5 m across: plump round stones in warm greys and mauve, a pale brushed top light, dark even joints
plump = 0.7        # how round the stones are
w    = worley(scale=7, jitter=0.75, bend=0.12, seed=1)
r, s = tile_random(w.id, seed=2).value, tile_random(w.id, seed=3).value
e    = w.border
dome = e.smoothstep(0.0, 0.42 * plump + 0.08).pow(0.45)
face = e.smoothstep(0.03, 0.055)
brush = warp(fbm(freq=12, octaves=3, gain=0.45, seed=4), amount=0.04, freq=8, seed=5)
col  = ramp(r, [(0, "#a39a94"), (0.3, "#b8aca0"), (0.55, "#9a90a0"), (0.8, "#c4b49c")], interpolation="constant")
col  = mix(col * 0.72, col * 1.12, (dome + 0.35 * (brush - 0.5)).smoothstep(0.62, 0.8))
col  = mix(col, "#e6dccb", (dome + 0.5 * (brush - 0.5) - 0.9).smoothstep(0, 0.04) * 0.6)
crk  = crack_line(count=(5, 5), start=(0.3, 0.2), end=(0.7, 0.75), chance=0.35, width=0.004, wiggle=0.4, branches=1, rough=0, seed=6).depth * face
material(relief=0.045, tile_size=1.5, base=surface(albedo=mix(mix("#4a4148", col, face), "#6b5f66", crk.smoothstep(0.2, 0.5)), roughness=0.86, height=0.85 * dome + 0.1 * s * face - 0.1 * crk))
