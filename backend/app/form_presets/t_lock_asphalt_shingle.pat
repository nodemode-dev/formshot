# T-lock shingle roof, 1.6 m across: old interlocking roof felt, T-shaped tongues hooked into the row below making a woven pattern, faded moss green granules
worn = 0.4         # granules washed off
grime = 0.3        # dirt
@pixel(units=8, out="h1 id e")
def lay(x, y):
    j = floor(y)
    f = y - j
    u = x / 1.3333333 + 0.5 * (j % 2)
    i = floor(u)
    a = (u - i - 0.5) * 1.3333333
    b = abs(a)
    ne = max(b - 0.20 - 0.24 * smoothstep(f, 0.40, 0.44), f - 0.72)
    tongue = f < 0.72 and b < 0.21 + 0.24 * (f > 0.40)
    j2, i2 = j, i % 6
    if tongue:
        j2, i2 = (j + 7) % 8, 10 + i % 6
        e = min(0.72 - f, 0.21 + 0.24 * (f > 0.40) - b)
        if f <= 0.40:
            e = 0.21 - b
        return 0.62 - 0.12 * f, 1 + i2 + 20 * j2, e
    e = min(0.6667 - b, 1 - f)
    return 0.22 + 0.25 * f, 1 + i2 + 20 * j, min(e, max(ne, 0.0))
w    = lay()
g    = aggregate(size=0.0045, smallest=0.002, amount=0.95, large=0.5, proud=0.8, seed=1591)
own  = tile_random(w.id, seed=1592).value
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1593)
bl   = fbm(freq=34, octaves=4, gain=0.7, seed=1594)
gr   = tile_random(g.id, seed=1595).value
wall = ramp((0.62 * gr + 0.5 * (own - 0.5) + 0.35 * (bl - 0.5) + 0.2).clamp(), [(0, "#3f463b"), (0.25, "#5f6a57"), (0.5, "#848e76"), (0.75, "#a9ae98"), (1, "#4e5548")]) * (0.6 + 0.5 * g.height)
lost = (soft + 0.25 * bl + 0.2 * w.e.smoothstep(0.06, 0.0) - 1.0 + 0.55 * worn).smoothstep(0, 0.08)
wall = mix(wall, "#2e2d2a" * (0.7 + 0.6 * bl), 0.9 * lost * (gr - 0.25).smoothstep(0, 0.1))
wall = mix(wall, "#5c5445", 0.6 * grime * soft.smoothstep(0.45, 0.75)) * (0.45 + 0.55 * w.e.smoothstep(0.0, 0.03))
material(relief=0.013, tile_size=1.6, base=surface(albedo=wall, roughness=0.95, height=w.h1 + 0.2 * g.height))
