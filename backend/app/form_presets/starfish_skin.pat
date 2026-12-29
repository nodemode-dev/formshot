# Starfish skin, 6 cm across: orange back set with rows of pale beads and small spines
beads = 0.6        # height of the beads
w    = worley(scale=16, bend=0.15, seed=1)
s    = worley(scale=60, bend=0.4, seed=2)
r    = tile_random(w.id, seed=3).value
dome = (1 - 2.6 * w.f1 * w.f1).clamp().pow(0.5)
tiny = (1 - 1.6 * s.f1).clamp()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=4)
on   = dome.smoothstep(0.1, 0.4)
base = mix("#a8431c", "#d9772f", 0.6 * soft + 0.4 * tiny)
col  = mix(base, mix("#e0a56a", "#f0d5ab", r), on)
material(relief=0.02, tile_size=0.06, base=surface(albedo=col, roughness=0.5 + 0.16 * tiny, height=0.2 * soft + 0.15 * tiny * (1 - on) + beads * dome * (0.7 + 0.3 * r)))
