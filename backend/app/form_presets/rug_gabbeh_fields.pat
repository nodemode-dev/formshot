# Gabbeh rug, 1.6 m across: broad glowing fields of ochre, rust and green with a tiny tree, goats and people, thick hand-spun nomad wool
worn   = 0.15       # worn thin by feet
abrash = 0.55      # uneven dye from row to row
goats = [(52, 20, 1), (66, 24, 0), (30, 52, 1), (78, 48, 1), (12, 84, 0), (60, 88, 1)]
folk = [(84, 18, 1), (48, 50, 1), (56, 52, 0), (34, 82, 0)]
@pixel(units=96, out="color height id")
def field(x, y):
    x, y = (x + 0) % 96, (y + 20.3) % 96
    i, j = floor(x), floor(y)
    p, q = i, j
    e = 34 + round(3 * sin(6.2832 * i / 96) + 1.5 * sin(6.2832 * 3 * i / 96 + 1))
    f = 70 + round(2 * sin(6.2832 * i / 96 + 2.5))
    c = "#c98a2f"
    if j >= e:
        c = "#a8482c"
    if j >= f:
        c = "#6f7a3c"
    if abs(j - e) < 1 or abs(j - f) < 1:
        c = "#3b2c28"
    a, b = abs(i - 20), j - 16
    if a < 1 and b > -2 and b < 9:
        c = "#4a3226"
    if hypot(a, b + 4) < 6 and (a + b) % 2 < 1:
        c = "#4f6b3a"
    for gx, gy, gc in goats:
        u, v = i - gx, j - gy
        if (abs(u) <= 3 and abs(v) <= 1) or ((abs(u) == 3 or abs(u) == 1) and v >= 0 and v <= 4) or (u >= 3 and u <= 5 and v <= -1 and v >= -3) or (u == 4 and v == -5) or (u == 3 and v == -4):
            c = "#efe2c4" if gc > 0 else "#2f2726"
    for gx, gy, gc in folk:
        u, v = abs(i - gx), j - gy
        if (v >= 0 and v < 6 and u <= v * 0.55) or (v >= -3 and v < 0 and u <= 1):
            c = "#e9dcb8" if v < 0 else ("#2f4a6b" if gc > 0 else "#c9562f")
    if (i * 7 + j * 13) % 61 < 1 and rnd(i, j, 9) < 0.5:
        c = c * 0.75
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.0 * (a * a + b * b), 0))
    return c, z, 1 + i + 96 * j
k    = field()
r    = tile_random(k.id, seed=301).value
fuzz = fbm(freq=125, octaves=5, gain=1.0, seed=287)
dye  = aniso_noise(scale=(2, 22), octaves=4, gain=0.6, seed=25)
soft = warp(fbm(freq=4, octaves=8, gain=0.66, seed=883), amount=0.04, freq=6, octaves=3, seed=166)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.016, tile_size=1.6, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.94 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
