# Soumak rug, 90 cm across: wrapped flatweave with slanting chain-like rows, cross medallions and S figures in rust, blue and straw
worn   = 0.2       # rubbed and faded
abrash = 0.25      # uneven dye from row to row
@pixel(units=72, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    p, q = (i % 36) - 17.5, (j % 36) - 17.5
    a, b = abs(p), abs(q)
    c = "#a2502f"
    m = max(a, b)
    if (a < 4 or b < 4) and m < 14 or (a < 9 and b < 9):
        c = "#2a4560"
    if (a < 2.4 or b < 2.4) and m < 12 or (a < 7 and b < 7):
        c = "#ddc28a"
    if a < 5 and b < 5:
        c = "#a2502f"
    if a + b < 4.5:
        c = "#2a4560"
    u, w = p - (18 if p > 0 else -18), q - (18 if q > 0 else -18)
    if abs(u) < 5.5 and abs(w) < 5.5:
        c = "#ddc28a" if (abs(w) > 3.6) or abs(w) < 1 or (abs(u) > 3.6 and u * w < 0) else "#a2502f"
    s = 1 - 2 * (j % 2)
    u = x + s * (y - j - 0.5) * 0.9
    a, b = u - floor(u) - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.2 * a * a, 0)) * sqrt(max(1 - 3.6 * b * b, 0))
    return c, z, 1 + i + 72 * j
k    = field()
r    = tile_random(k.id, seed=861).value
fuzz = fbm(freq=149, octaves=5, gain=1.0, seed=831)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=505)
soft = warp(fbm(freq=3, octaves=8, gain=0.66, seed=435), amount=0.04, freq=6, octaves=3, seed=342)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.012, tile_size=0.9, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.92 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
