# Playground surface, 50 cm across: rolled rubber granules in teal, sky and cream, springy and open
w    = worley(scale=70, bend=0.45, seed=1)
r, q = tile_random(w.id, seed=2).value, tile_random(w.id, seed=3).value
cream = 0.2        # share of cream granules
bump = w.border.smoothstep(0, 0.3)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=4)
soft = fbm(freq=5, octaves=6, gain=0.62, seed=5)
hue  = ramp(r, [(0, "#1f7f86"), (0.5, "#4aa3c9"), (0.8, "#2f9a94")], interpolation="constant")
col  = mix(hue, "#e3d9bd", (cream - q).smoothstep(0, 0.005)) * (0.45 + 0.45 * bump + 0.25 * fine)
material(relief=0.012, tile_size=0.5, base=surface(albedo=mix(col, "#5f5a50", soft.smoothstep(0.5, 0.8) * (1 - bump) * 0.6), roughness=0.86, height=0.55 * bump + 0.35 * q + 0.08 * fine))
