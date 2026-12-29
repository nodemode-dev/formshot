# Woven paper strips, 30 cm across: strips cut from painted sheets woven in a two-over-one-under step, watercolour blots broken up by the crossing, torn fibres at the edges
torn = 0.4         # torn edges
@pixel(units=12, out="z k id e")
def strips(x, y):
    i, j = floor(x), floor(y)
    f, g = x - i - 0.5, y - j - 0.5
    f += 0.03 * noise(x, y, 0.4, 3, 2221) + 0.05 * torn * noise(x, y, 0.1, 0.1, 2222)
    g += 0.03 * noise(x, y, 3, 0.4, 2223) + 0.05 * torn * noise(x, y, 0.1, 0.1, 2224)
    up = (i + j) % 3 == 0
    a, b = abs(f), abs(g)
    if up:
        e = 0.46 - a
        z = 0.7 - 0.9 * b * b
        k, me = 1, 1 + i % 12
        if e < 0:
            e, z, k, me = 0.46 - b, 0.4, 0, 20 + j % 12
    else:
        e = 0.46 - b
        z = 0.6 + 0.1 * cos(6.2832 * (x - y) / 3) - 0.5 * smoothstep(a, 0.4, 0.5) * 0
        k, me = 0, 20 + j % 12
        if e < 0:
            e, z, k, me = 0.46 - a, 0.35, 1, 1 + i % 12
    if e < 0:
        z = 0.05
    return z, k, me, e
s    = strips()
r    = tile_random(s.id, seed=2225).value
def blot(f1, f2, seed):
    return warp(fbm(freq=f1, octaves=5, gain=0.5, seed=seed), amount=0.12, freq=f2, octaves=3, seed=seed + 1)
a, b = blot(3, 4, 2226), blot(4, 3, 2230)
tooth = fbm(freq=80, octaves=4, gain=0.78, seed=2234)
wa   = ramp(a, [(0.25, "#b8443c"), (0.42, "#e08a50"), (0.52, "#eecb8c"), (0.65, "#e8dfc8"), (0.8, "#d88a80")])
wb   = ramp(b, [(0.25, "#28486c"), (0.42, "#4a86a0"), (0.52, "#a8ccc4"), (0.65, "#e4e4d6"), (0.8, "#6a92b4")])
col  = mix(wa, wb, s.k) * (0.86 + 0.14 * tooth + 0.1 * r)
material(relief=.012, tile_size=0.3, base=surface(albedo=mix(mix("#55483c", col, s.e.smoothstep(-0.01, 0.01)), "#f0ebe0", (0.05 * torn + 0.012 - s.e).smoothstep(0, 0.02) * s.e.smoothstep(0, 0.01) * 0.8), roughness=0.84 + 0.08 * tooth, height=s.z + 0.05 * tooth))
