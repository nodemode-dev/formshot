# Fresh noodles, 15 cm across: thick strands looped over one another, eggy yellow, oiled
def strands(n, seed):
    return scratches(count=n, length=(0.3, 0.5), width=0.024, angle_spread=180, curve=1.0, depth=(0.5, 1), profile="round", seed=seed)
a, b, c, e = strands(26, 1), strands(26, 2), strands(26, 3), strands(26, 4)
oil  = 0.6         # oil on the strands
la, lb, lc, le = 0.72 * a.smoothstep(0, 0.02) + 0.28 * a, 0.52 * b.smoothstep(0, 0.02) + 0.28 * b, 0.32 * c.smoothstep(0, 0.02) + 0.28 * c, 0.12 * e.smoothstep(0, 0.02) + 0.28 * e
h    = max(max(la, lb), max(lc, le))
soft = fbm(freq=9, octaves=5, gain=0.6, seed=5)
fine = fbm(freq=80, octaves=3, gain=0.8, seed=6)
col  = mix("#b57c28", "#f5d689", 0.75 * h + 0.15 * soft + 0.1 * fine)
material(relief=0.055, tile_size=0.15, base=surface(albedo=mix("#6b4413", col, h.smoothstep(0.05, 0.25)), roughness=0.42 - 0.3 * oil + 0.1 * fine, height=h + 0.01 * fine))
