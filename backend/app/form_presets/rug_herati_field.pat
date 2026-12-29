# Herati pattern rug, 90 cm across: small all-over persian pattern, rosette inside a diamond with four curved leaves around it, madder red
worn   = 0.25       # worn thin by feet
abrash = 0.25      # uneven dye from row to row
@pixel(units=120, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    p, q = (i % 40) - 19.5, (j % 30) - 14.5
    a, b = abs(p), abs(q)
    c = "#7d2427"
    d = a / 12.5 + b / 10
    if abs(d - 1) < 0.1:
        c = "#d8b878"
    r, t = hypot(a, b), atan2(b, a)
    e = r - 4.2 - 1.1 * cos(8 * t)
    if e < 0:
        c = "#dcc79a"
        if e < -1.6:
            c = "#c0563f"
        if r < 1.5:
            c = "#24304f"
    u, w = (a - 13.5) * 0.75 + (b - 9.5) * -0.66, (a - 13.5) * 0.66 + (b - 9.5) * 0.75
    w = w - 0.055 * u * u + 1
    if abs(w) < 2.7 * (1 - (u / 6.0) ** 2) and abs(u) < 6:
        c = "#2f5a5c"
        if abs(w) < 0.7:
            c = "#b9b27a"
    s = hypot(19.5 - a, b) - 3.4 - 0.9 * cos(5 * atan2(b, 19.5 - a))
    if s < 0:
        c = "#d79a45" if s > -2 else "#24304f"
    s = hypot(a, 14.5 - b) - 3.0 - 0.8 * cos(6 * atan2(14.5 - b, a))
    if s < 0:
        c = "#e0cfa6" if s > -1.8 else "#a03a35"
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.0 * (a * a + b * b), 0))
    return c, z, 1 + i + 120 * j
k    = field()
r    = tile_random(k.id, seed=255).value
fuzz = fbm(freq=139, octaves=5, gain=1.0, seed=61)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=723)
soft = warp(fbm(freq=3, octaves=8, gain=0.66, seed=249), amount=0.04, freq=6, octaves=3, seed=40)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.01, tile_size=0.9, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.94 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
