# Garden carpet, 1.6 m across: square beds divided by water channels, cypress, flowering shrub, willow and star flower in turn, bakhtiari style
worn   = 0.25       # worn thin by feet
abrash = 0.25      # uneven dye from row to row
@pixel(units=128, out="color height id")
def field(x, y):
    x, y = (x + 16.3) % 128, (y + 16.3) % 128
    i, j = floor(x), floor(y)
    p, q = i % 32, j % 32
    u, v = floor(i / 32), floor(j / 32)
    kind = (u + 2 * v) % 4
    a, b = p - 15.5, q - 15.5
    ground = ((u + v) % 2)
    c = "#c8b185"
    if p < 3 or q < 3:
        c = "#36688a"
        if (p + q) % 4 < 1.5:
            c = "#a9c3c2"
    if p == 3 or q == 3 or p == 31 or q == 31:
        c = "#3a2620"
    if min(p, q) > 3 and max(p, q) < 31:
        c = "#8c2f2b" if kind < 1 else "#d9c79c"
        if kind == 1:
            c = "#28405c"
        if kind == 3:
            c = "#55683f"
        a = abs(a - 1)
        if kind == 0:
            w = 6.2 * sin(3.14159 * clamp((b + 12) / 23, 0, 1)) ** 0.7
            if a < w and b < 9:
                c = "#2f5140" if (a + b) % 4 > 1 else "#6d8a55"
            if a < 1.1 and b >= 8 and b < 13:
                c = "#c99a55"
        if kind == 1:
            if a < 0.9 and b > -6:
                c = "#8a9a58"
            for n in range(3):
                d = hypot(a - 5.5 + 1.2 * n, b - 5 + 6 * n)
                if d < 3.1:
                    c = "#d98c7a" if d > 1.4 else "#e7cf8a"
                if abs(b - 7 + 6 * n + 0.5 * a) < 0.8 and a < 5 - n:
                    c = "#8a9a58"
        if kind == 2:
            r, t = hypot(a, b), atan2(b, a)
            if r < 8 + 2.6 * cos(8 * t):
                c = "#a03c30"
            if r < 5.2 + 1.5 * cos(8 * t):
                c = "#28405c"
            if r < 2.4:
                c = "#e0b055"
        if kind == 3:
            if a < 1.2 and b > -2:
                c = "#5a3a28"
            if abs(hypot(a, b + 1) - 7) < 5 and b < 6 and (round(a) % 3) < 1.5 and b > -9 + 0.12 * a * a:
                c = "#a5b56b"
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.0 * (a * a + b * b), 0))
    return c, z, 1 + i + 128 * j
k    = field()
r    = tile_random(k.id, seed=876).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=370)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=168)
soft = warp(fbm(freq=4, octaves=8, gain=0.66, seed=790), amount=0.04, freq=6, octaves=3, seed=803)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.009, tile_size=1.6, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.94 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
