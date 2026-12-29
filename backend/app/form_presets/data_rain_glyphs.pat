# Data rain, 1 m across: falling columns of invented angular signs in violet and ice blue, bright heads and fading tails, black glass behind
glow = 0.6         # brightness
@pixel(units=24, out="ink lum head")
def rain(x, y):
    i = floor(x)
    j = floor(y * 0.75)
    u, v = (x - i - 0.5) / 0.4, (y * 0.75 - j - 0.5) / 0.42
    k = 2 + floor(rnd(i, 1, 1291) * 1.99)
    ln = 18 / (1 + (rnd(i, 2, 1291) > 0.5))
    ph = (j - floor(18 * rnd(i, 3, 1291))) % ln
    t = ph / ln
    lum = 0.12 + 0.88 * t ** 1.2
    hd = ph > ln - 1.5
    if rnd(i, 4, 1291) < 0.12:
        lum = 0
    s = i + 40 * j
    d = 9
    for m in range(4):
        a = floor(rnd(s, m, 1292) * 9)
        b = floor(rnd(s, m, 1293) * 9)
        p0, q0 = (a % 3 - 1) * 0.72, (floor(a / 3) - 1) * 0.78
        if m % 2 == 0:
            p1, q1 = (b % 3 - 1) * 0.72, q0
        else:
            p1, q1 = p0, (floor(b / 3) - 1) * 0.78
        e, w = line(u, v, p0, q0, p1, q1)
        d = min(d, e)
    return smoothstep(d, 0.2, 0.08), lum, hd + 0
s    = rain()
soft = fbm(freq=5, octaves=6, gain=0.6, seed=1294)
fine = fbm(freq=80, octaves=3, gain=0.85, seed=1295)
lit  = s.ink * s.lum
halo = lit.blur(0.006)
col  = mix(mix("#7a4af0", "#3fc0f0", s.lum.smoothstep(0.1, 0.8)), "#e8f0f6", s.head * 0.9)
material(relief=0.0015, tile_size=1.0, base=surface(albedo=mix(mix("#20262a", "#2a2a4c", halo), col, lit * 0.95), roughness=0.07 + 0.2 * soft.smoothstep(0.48, 0.75) + 0.05 * fine, height=0.5 + 0.1 * lit, emissive=(col * lit * 3 + "#6a50ff" * halo * 0.5) * glow * 2.2))
