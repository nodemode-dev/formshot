# Hexagonal wood block paving, 1 m across: end-grain street blocks laid in tar, rounded by hooves and wheels, rings worn into ridges
wear  = 0.5  # how rounded the blocks are
dirt  = 0.45  # street dirt
@helper
def endgrain(p, q, me, dens):
    """growth rings of a sawn end: p, q from the pith; ring 0..1, distance, direction"""
    r = hypot(p, q * (0.88 + 0.24 * rnd(me, 1, 71)))
    r += 0.05 * noise(p + 3.7 * me, q, 0.9, 0.9, 72) + 0.012 * noise(p + 1.9 * me, q, 0.2, 0.2, 73)
    s = r * dens + 0.6 * noise(r * 5 + me, 0.5, 1, 9, 74)
    f = s - floor(s)
    return smoothstep(f, 0.15, 0.85) * (1 - smoothstep(f, 0.9, 1)), r, atan2(q, p) / 6.28319 + 0.5

@helper
def split_(ang, r, me, R):
    """drying cracks from the pith outwards"""
    c = 0
    for k in range(5):
        a = rnd(me, 10 + k, 75) + 0.012 * noise(r * 6, k + 0.5, 1, 1, 76)
        d = abs(ang - a - round(ang - a)) * 6.28319 * r
        w = R * 0.035 * rnd(me, 20 + k, 75) ** 2 * smoothstep(r, 0.02 * R, 0.4 * R) * smoothstep(r, R, 0.5 * R)
        c = max(c, smoothstep(d, w + 0.002, w * 0.4) * (w > 0.0015))
    return c

@helper
def hexcell(x, y, N, R):
    """nearest centre of a honeycomb, N across and R rows: way from it, column, row"""
    z = y * R / units
    X = x * N / units
    best, dx, dy, ci, cj = 9, 0, 0, 0, 0
    for m in range(2):
        j = 2 * round((z - m) / 2) + m
        i = round(X - 0.5 * m)
        px, py = X - i - 0.5 * m, (z - j) * 0.866
        if hypot(px, py) < best:
            best, dx, dy, ci, cj = hypot(px, py), px, py, i % N, j % R
    return dx, dy, ci, cj

@pixel(units=6, out="d id ring crack")
def blocks(x, y):
    dx, dy, i, j = hexcell(x, y, 5, 6)
    me = 1 + i + 5 * j
    d = 0.5 - max(abs(dx), max(abs(dx * 0.5 + dy * 0.866), abs(dx * 0.5 - dy * 0.866))) + 0.02 * fbm(x, y, 0.3, 0.3, 99, 4)
    a, b = dx + 0.6 * (rnd(me, 1, 100) - 0.5), dy + 0.6 * (rnd(me, 2, 100) - 0.5)
    g, r, w = endgrain(a, b, me, 11 + 6 * rnd(me, 3, 100))
    return d, me, g, split_(w, r, me, 0.6)
b    = blocks()
r    = tile_random(b.id, seed=5618).value
f    = fine_detail(id=b.id, size=0.03, specks=0.4, pits=0.4, seed=4944)
top  = b.d.smoothstep(0.02, 0.05 + 0.2 * wear)
face = b.d.smoothstep(0.025, 0.05)
soil = (fbm(freq=6, octaves=8, gain=0.66, seed=430) + 0.5 * (1 - top) - 0.95 + 0.8 * dirt).smoothstep(0, 0.25)
wood = mix("#8d6f50", "#54402e", b.ring) * (0.55 + 0.35 * r + 0.55 * f.tone)
wood = mix(mix(wood, "#1f1813", b.crack), mix("#4a4138", "#6d6254", f.tone), soil * 0.75)
material(relief=0.014, tile_size=1, base=surface(albedo=mix(mix("#211f1e", "#383432", f.tone), wood, face), roughness=mix(0.6, 0.85, face), height=0.8 * top + 0.08 * b.ring * face + 0.08 * r * face + 0.07 * f.height - 0.2 * b.crack * face))
