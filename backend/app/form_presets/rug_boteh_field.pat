# Paisley field rug, 1 m across: rows of leaning paisley drops on deep blue, each row turned the other way, persian style knotted wool
worn   = 0.3       # worn thin by feet
abrash = 0.25      # uneven dye from row to row
@pixel(units=120, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    v = floor(j / 20)
    p, q = (i + 12 * (v % 2)) % 24 - 12, j % 20 - 10
    f = 1 - 2 * (v % 2)
    t = clamp((6.5 - q) / 14.5, 0, 1)
    m = f * (p + 0.5) - 6.0 * max(t - 0.45, 0) ** 1.5 * 2.2 + 1.2
    w = 6.4 * sqrt(max(1 - ((q - 2.5) / 5.6) ** 2, 0)) if q > 2.5 else 6.4 * (1 - smoothstep(t, 0.25, 1.05)) ** 0.8
    c = "#1f2c4a"
    who = floor((i + 12 * (v % 2)) / 24) % 5 + 5 * v
    if abs(m) <= w and q < 8.1:
        c = "#e2cfa4"
        if abs(m) <= w - 1.5:
            c = "#a9372f" if who % 3 > 0 else "#3f7a78"
        if hypot(m, q - 2) < 3.2:
            c = "#d9a14a"
        if hypot(m, q - 2) < 1.6:
            c = "#1f2c4a"
    if (abs(p + 12 * f * 0 - 11) < 1.1 and abs(q - 7) < 1.1) or abs(p + 11) + abs(q + 5) < 2:
        c = "#b8503c"
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.0 * (a * a + b * b), 0))
    return c, z, 1 + i + 120 * j
k    = field()
r    = tile_random(k.id, seed=712).value
fuzz = fbm(freq=132, octaves=5, gain=1.0, seed=774)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=476)
soft = warp(fbm(freq=3, octaves=8, gain=0.66, seed=450), amount=0.04, freq=6, octaves=3, seed=191)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.01, tile_size=1.0, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.94 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
