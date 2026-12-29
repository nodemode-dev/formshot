# Caucasian star rug, 1.2 m across: large stepped eight-pointed stars with hooked edges and small comb figures, strong red, indigo, ivory and gold
worn   = 0.3       # worn thin by feet
abrash = 0.25      # uneven dye from row to row
@pixel(units=96, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    p, q = i % 48, j % 48
    a, b = abs(p - 23.5), abs(q - 23.5)
    who = (floor(i / 48) + floor(j / 48)) % 2
    m, n = max(a, b), min(a, b)
    st = max(m + 0.42 * n, 1.12 * (a + b) * 0.76)
    star = min(max(a, b), (a + b) * 0.7071) + 0.0
    c = "#9c2b2b"
    if star < 18:
        c = "#e8d9b4"
    if star < 16.5:
        c = "#23365c" if who < 1 else "#2f6157"
        if (floor(m) + 2 * floor(n / 2)) % 6 < 2 and star > 11:
            c = "#d9a440"
    if star < 10.5:
        c = "#e8d9b4"
    if star < 9:
        c = "#a8322e"
    if a + b < 7:
        c = "#23365c" if (a + b) > 3.5 else "#e8d9b4"
    u, v = abs(a - 23.5), abs(b - 23.5)
    if u + v < 9:
        c = "#e8d9b4" if u + v > 7 else "#23365c"
        if u + v < 4:
            c = "#d9a440"
    elif star > 20 and (floor(u) % 4 < 1.5) and v < 9 + 0.0 * u and v > 1 and u < 16:
        c = "#d9a440" if v < 5 else "#23365c"
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.0 * (a * a + b * b), 0))
    return c, z, 1 + i + 96 * j
k    = field()
r    = tile_random(k.id, seed=312).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=822)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=844)
soft = warp(fbm(freq=4, octaves=8, gain=0.66, seed=706), amount=0.04, freq=6, octaves=3, seed=367)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.01, tile_size=1.2, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.94 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
