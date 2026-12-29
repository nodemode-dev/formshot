# Laminated shingle roof, 1.6 m across: thick double-layer bitumen shingles with dragon-tooth cut-outs of random width, driftwood brown blend and painted shadow lines
worn = 0.25        # granules washed off
blend = 0.6        # how much the colours change
@pixel(units=12, out="h1 id e shade")
def lay(x, y):
    x, y = (x + 0.6) % 12, (y + 0.75) % 12
    r = y * 0.6666667
    j = floor(r)
    f = r - j
    u = (x + 12 * rnd(j, 1, 7)) % 12
    i = floor(u / 1.2)
    a = u - 1.2 * i
    lo, hi = 0.10 + 0.30 * rnd(i, j, 2), 0.72 + 0.36 * rnd(i, j, 3)
    lo, hi = lo + 0.06 * f, hi - 0.06 * f
    e = min(a - lo, hi - a)
    t = smoothstep(e, 0.0, 0.03)
    return 0.15 + 0.35 * f + 0.33 * t, 1 + i + 10 * j + 100 * (e > 0), min(abs(e), (1 - f) * 1.5), (1 - t) * smoothstep(f, 0.45, 0.0) + 0.5 * (1 - t)
w    = lay()
g    = aggregate(size=0.0045, smallest=0.002, amount=0.95, large=0.5, proud=0.8, seed=1581)
own  = tile_random(w.id, seed=1582).value
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1583)
bl   = fbm(freq=34, octaves=4, gain=0.7, seed=1584)
gr   = tile_random(g.id, seed=1585).value
wall = ramp((0.62 * gr + 0.5 * (own - 0.5) + 0.35 * (bl - 0.5) + 0.2).clamp(), [(0, "#43382e"), (0.25, "#6a5a49"), (0.5, "#8f7d68"), (0.75, "#b8a78f"), (1, "#574a3f")]) * (0.6 + 0.5 * g.height)
wall = wall * mix(0.9, 0.62 + 0.8 * own, blend) * (1 - 0.45 * w.shade)
lost = (soft + 0.25 * bl - 0.92 + 0.45 * worn).smoothstep(0, 0.08)
wall = mix(wall, "#2f2c29" * (0.7 + 0.6 * bl), 0.8 * lost * (gr - 0.3).smoothstep(0, 0.1))
material(relief=0.016, tile_size=1.6, base=surface(albedo=wall, roughness=0.95, height=w.h1 + 0.16 * g.height))
