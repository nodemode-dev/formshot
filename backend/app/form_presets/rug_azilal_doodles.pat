# Azilal Moroccan rug, 1.5 m across: cream wool with loose hand-drawn lozenges, ladders and dots in pink, orange, green and black, playful berber village rug
worn   = 0.15       # trodden flat
abrash = 0.25      # uneven dye from row to row
pal = ["#c9466f", "#e0873a", "#4d7f62", "#2b2a2c", "#d9b13e", "#5a5fa0"]
@pixel(units=96, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    p, q = x + 2.6 * noise(x, y, 22, 22, 41) + 0.8 * noise(x, y, 5, 5, 42), y + 2.6 * noise(x, y, 20, 20, 43) + 0.8 * noise(x, y, 5, 5, 44)
    c = "#e6dcc6"
    u, v = floor(p / 32), floor(q / 24)
    a, b = p - 32 * u - 16, q - 24 * v - 12
    who = (u % 3) + 3 * (v % 4)
    k = rnd(who, 1, 45)
    ink = pal[floor(rnd(who, 2, 46) * 5.99)]
    d = abs(a) / 12 + abs(b) / 9.5
    if k < 0.5:
        if abs(d - 0.95) < 0.13:
            c = ink
        if abs(d - 0.45) < 0.13:
            c = pal[floor(rnd(who, 3, 47) * 5.99)]
    if k >= 0.5 and k < 0.75:
        if abs(abs(a) - 5) < 1 or (abs(a) < 5 and b % 5 < 1.6):
            c = ink
    if k >= 0.75:
        if abs(b - 4 * abs((a + 16) % 8 - 4) / 4 * 2 + 3) < 1.2 or abs(b + 8 - 8 * abs((a + 16) % 8 - 4) / 4) < 1.1:
            c = ink
    if hypot(a - 16 * (1 if a > 0 else -1), b) < 2.4:
        c = pal[floor(rnd(floor(p / 32 + 0.5) % 3, v % 4, 48) * 5.99)]
    a, b = x - i - 0.5 + 0.25 * (rnd(i, j, 3) - 0.5), y - j - 0.5 + 0.25 * (rnd(i, j, 4) - 0.5)
    z = sqrt(max(1 - 3.6 * a * a - 2.6 * b * b, 0)) * (0.75 + 0.25 * rnd(i, j, 5))
    return c, z, 1 + i + 96 * j
k    = field()
r    = tile_random(k.id, seed=37).value
fuzz = fbm(freq=149, octaves=5, gain=1.0, seed=71)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=145)
soft = warp(fbm(freq=5, octaves=8, gain=0.66, seed=779), amount=0.04, freq=6, octaves=3, seed=238)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.02, tile_size=1.5, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.95 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
