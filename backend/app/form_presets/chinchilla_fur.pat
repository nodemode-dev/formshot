# Chinchilla fur, 15 cm across: plush blue-grey tufts so dense they stand in soft clumps, slate roots and dark-tipped ends
blue = 0.6         # blue cast of the grey
p    = pile(count=30, kind="cut", lean=0.25, angle=280, stray=0.9, clump=1, splay=0.95, fibres=40, twist=0.1, uneven=0.9, seed=191)
puff = worley(scale=9, bend=0.6, seed=192)
hill = (1 - puff.f1).clamp()
fine = fbm(freq=128, octaves=4, gain=1.0, seed=193)
tone = 0.55 * p.tone + 0.3 * hill + 0.2 * fine
col  = ramp(tone, [(0.15, "#3d434b"), (0.4, "#7b8590"), (0.62, "#c3cad0"), (0.8, "#e4e6e6"), (0.95, "#8b9198")])
col  = mix(grayscale(col) * "#f4efe8", col, blue)
material(relief=0.05, tile_size=0.15, base=surface(albedo=col, roughness=0.94, height=0.5 * p.height + 0.45 * hill))
