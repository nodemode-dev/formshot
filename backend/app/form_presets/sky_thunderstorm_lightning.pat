# Lightning in storm clouds, 1000 m across: forked bolts tearing through heavy blue-black cloud, the billows round them lit from inside
f = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=71) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=72) - 0.5)
flash = 0.6        # brightness of the lightning
a    = crack_line(start=(0.2, 0.02), end=(0.42, 0.86), width=0.0055, wiggle=0.8, branches=9, branch_length=0.24, jagged=0.9, sub_branches=2, taper=0.6, rough=0.2, seed=73)
b    = crack_line(start=(0.74, 0.35), end=(0.95, 0.98), width=0.0035, wiggle=0.8, branches=7, branch_length=0.18, jagged=0.9, sub_branches=2, taper=0.7, rough=0.2, seed=74)
bolt = max(a.depth, 0.8 * b.depth).smoothstep(0.05, 0.5)
near = max((0.16 - a.dist).smoothstep(0, 0.16), 0.75 * (0.12 - b.dist).smoothstep(0, 0.12))
halo = (0.02 - min(a.dist, b.dist)).smoothstep(0, 0.02)
w1   = warp(worley(scale=5, seed=75).f1, by=f, amount=0.12)
w2   = warp(worley(scale=13, seed=76).f1, by=f, amount=0.08)
fine = fbm(freq=16, octaves=7, gain=0.6, seed=77)
h    = 0.55 * (1 - w1) + 0.28 * (1 - w2) + 0.2 * fine
lit  = near.pow(1.5) * h.smoothstep(0.2, 0.75)
col  = ramp(h, [(0.15, "#23262f"), (0.4, "#3a4150"), (0.65, "#59616f"), (0.9, "#858b96")])
col  = mix(mix(col, "#a99cc8", lit * 0.6), "#f0eeee", bolt)
em   = mix("#000000", "#6a58d8", (lit * 0.5 + halo * 0.4).clamp()) + mix("#000000", "#e8e0ff", bolt) * 3
material(relief=0.055, tile_size=1000, base=surface(albedo=col, roughness=0.93, height=h, emissive=em * (0.2 + 1.5 * flash)))
