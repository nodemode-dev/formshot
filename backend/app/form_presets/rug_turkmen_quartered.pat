# Turkmen main carpet, 1.1 m across: rows of wide quartered octagons joined by thin blue lines with small crosses between, oxblood and rust wool
worn   = 0.3       # worn thin by feet
abrash = 0.25      # uneven dye from row to row
@pixel(units=128, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    p, q = (i % 32) - 15.5, (j % 32) - 15.5
    a, b = abs(p), abs(q)
    c = "#7a2523"
    if a < 0.6 or b < 0.6:
        c = "#25304a"
    u, v = 15.5 - a, 15.5 - b
    if u + v < 6.5:
        c = "#e0cca0"
        if u + v < 5:
            c = "#a54630"
        if u < 1 or v < 1:
            c = "#25304a"
    g = max(max(a * 0.8, b * 1.15), (a + b) * 0.68)
    if g < 10.6:
        c = "#25304a"
    if g < 9.8:
        c = "#e0cca0" if (p * q > 0) else "#b04c35"
        if (a - 6.5) ** 2 / 9 + (b - 4.2) ** 2 / 3 < 1:
            c = "#8a2a28" if (p * q > 0) else "#e0cca0"
        if abs(a - 6.5) < 0.6 and b < 7.5:
            c = "#25304a"
    if a < 3.6 and b < 3.6 and g < 10:
        c = "#25304a"
        if a + b < 3.2:
            c = "#e0cca0"
        if a < 1 and b < 1:
            c = "#b04c35"
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.0 * (a * a + b * b), 0))
    return c, z, 1 + i + 128 * j
k    = field()
r    = tile_random(k.id, seed=720).value
fuzz = fbm(freq=156, octaves=5, gain=1.0, seed=238)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=196)
soft = warp(fbm(freq=5, octaves=8, gain=0.66, seed=314), amount=0.04, freq=6, octaves=3, seed=615)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.01, tile_size=1.1, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.94 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
