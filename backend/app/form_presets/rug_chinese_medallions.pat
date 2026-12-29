# Chinese cloud rug, 1.2 m across: round fretwork medallions and curling clouds in ivory and pale blue on deep blue, clipped peking style wool
worn   = 0.2       # worn thin by feet
abrash = 0.25      # uneven dye from row to row
@pixel(units=128, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    v = floor(j / 64)
    p, q = (i + 32 * v) % 64 - 31.5, j % 64 - 31.5
    r, t = hypot(p, q), atan2(q, p)
    c = "#2b4672"
    if r < 20:
        c = "#e9dcc0"
    if r < 18:
        c = "#5f86a8"
        s = (t / 6.2832 * 16) % 1
        if (r > 15.6) or (s < 0.24) or (r < 13.4) or (s > 0.5 and s < 0.74 and r > 14):
            c = "#e9dcc0"
    if r < 12:
        c = "#2b4672"
        e = r - 6.5 - 2.6 * abs(cos(3 * t))
        if e < 0:
            c = "#e9dcc0" if e > -1.8 else "#d5a56b"
        if r < 3:
            c = "#2b4672"
    for n in range(2):
        s = 1 - 2 * n
        a, b = (i + 32 * floor((j + 32) / 64) + 32) % 64 - 31.5, (j + 32) % 64 - 31.5
        a = a * 0.95
        d = hypot(a - 7 * s, b - 1.5 * s)
        w = atan2(b - 1.5 * s, (a - 7 * s) * s)
        if d < 7.2:
            sp = (d - 1.1 * w + 7) % 3.456
            c = "#e9dcc0" if sp > 1.3 or d > 6 else "#8fb0c4"
        if abs(b + 5.5 * s + 0.1 * a * s) < 1.7 - 0.08 * abs(a + 3 * s) and abs(a + 3 * s) < 14:
            c = "#8fb0c4"
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.0 * (a * a + b * b), 0))
    return c, z, 1 + i + 128 * j
k    = field()
r    = tile_random(k.id, seed=383).value
fuzz = fbm(freq=139, octaves=5, gain=1.0, seed=461)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=579)
soft = warp(fbm(freq=3, octaves=8, gain=0.66, seed=201), amount=0.04, freq=6, octaves=3, seed=648)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.012, tile_size=1.2, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.94 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
