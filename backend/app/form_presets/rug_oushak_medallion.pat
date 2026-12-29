# Oushak medallion carpet, 2.2 m across: one great lobed medallion with pendants in faded apricot, blue-grey and ivory, soft old turkish wool with scrolling stems
worn   = 0.45       # worn thin by feet
abrash = 0.35      # uneven dye from row to row
@pixel(units=160, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    p, q = abs(i - 79.5), abs(j - 79.5)
    r, t = hypot(p, q * 0.86), atan2(q * 0.86, p)
    c = "#c58a63"
    stem = abs(sin(0.21 * p + 2.4 * sin(0.115 * q)) + 0.5 * sin(0.2 * q)) 
    if stem < 0.13:
        c = "#8f8f7c"
    bx, by = (p % 26) - 13, ((q + 13 * (floor(p / 26) % 2)) % 26) - 13
    f = hypot(bx, by) - 4.2 - 1.3 * cos(6 * atan2(by, bx))
    if f < 0:
        c = "#e6d6b8" if f > -2 else "#7f97a3"
    k = hypot(79.5 - p, (79.5 - q)) - 40 - 4 * abs(cos(5 * atan2(79.5 - q, 79.5 - p)))
    if k < 2:
        c = "#e6d6b8"
    if k < 0:
        c = "#7f97a3"
        if abs(sin(0.35 * p) + sin(0.35 * q)) < 0.22:
            c = "#d9b98e"
    m = r - 46 - 5 * abs(cos(6 * t))
    pend = abs(p) / 9 + abs(q - 64) / 13
    if m < 2.2 or pend < 1.15:
        c = "#e6d6b8"
    if m < 0 or pend < 0.9:
        c = "#86999f"
        g = abs(sin(8 * t)) * 6 + 27
        if abs(r - g) < 1.4:
            c = "#e6d6b8"
        if r < 25 + 3 * cos(8 * t):
            c = "#d6a877"
        if abs(hypot(r - 17, 8 * sin(4 * t)) - 3) < 1.6:
            c = "#a5543f"
        if r < 9 + 2 * cos(8 * t):
            c = "#e6d6b8"
        if r < 5:
            c = "#a5543f"
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.0 * (a * a + b * b), 0))
    return c, z, 1 + i + 160 * j
k    = field()
r    = tile_random(k.id, seed=799).value
fuzz = fbm(freq=139, octaves=5, gain=1.0, seed=541)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=483)
soft = warp(fbm(freq=4, octaves=8, gain=0.66, seed=697), amount=0.04, freq=6, octaves=3, seed=120)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.01, tile_size=2.2, base=surface(albedo=mix(wool, "#c2b08f" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.94 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
