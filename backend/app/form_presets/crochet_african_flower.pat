# Crochet flower hexagons, 50 cm across: six-petalled flowers with outlined petals in every hexagon, patchwork ball pattern in warm brights
fluffy = 0.3       # loose fibres
wools = ["#d1503f", "#e58a3c", "#d8a93a", "#b43d63", "#7a8f45", "#3f7d8a", "#8a4f7d"]
@helper
def hexa(x, y):
    a, b = round(x), 2 * round(y * 0.6)
    c, d = round(x - 0.5) + 0.5, 2 * round((y * 1.2 - 1) / 2) + 1
    p, q = x - a, (y * 1.2 - b) * 0.866
    r, s = x - c, (y * 1.2 - d) * 0.866
    if p * p + q * q < r * r + s * s:
        return p, q, a % 5, b % 6
    return r, s, floor(c) % 5, d % 6
@helper
def posts(f, t, n):
    g = (f + 1) * 0.5 * n
    m = clamp(floor(g), 0, n - 1)
    u = (g - m - 0.5) * 2
    body = sqrt(max(1 - (u / 0.95) ** 2, 0))
    return body * smoothstep(t, 0.0, 0.14) * smoothstep(t, 1.03, 0.9), m, sin(9 * t + 2.4 * u + 2 * m)
@pixel(units=5, out="height id ply color")
def hook(x, y):
    p, q, i, j = hexa(x, y)
    a = atan2(q, p) + 0.5236
    k = floor(a / 1.0472)
    c = a - k * 1.0472 - 0.5236
    r = hypot(p, q) * 2
    who = i + 5 * j
    c1, c2 = wools[floor(rnd(who, 1, 65) * 6.99)], wools[floor(rnd(who, 2, 65) * 6.99)]
    lx, ly = r * cos(c), r * sin(c)
    pet = hypot((lx - 0.42) / 0.3, ly / 0.2)
    hexe = max(max(abs(p), abs(p) * 0.5 + abs(q) * 0.866), abs(p) * 0.5 + abs(q) * 0.866) * 2
    col, z, w, t = "#e9dfcb", 0, 0, 0
    if r < 0.17:
        z, w, col, t = sqrt(max(1 - ((r - 0.1) / 0.08) ** 2, 0)) * (0.75 + 0.25 * sin(12 * a)), 1, "#e8b83f", sin(20 * a)
    if r >= 0.17:
        f = atan2(ly, max(lx - 0.05, 0.01)) / 0.5
        z, w, t = posts(clamp(f, -1, 1), 0.5, 7)
        w = w + 3
        col = c1
        if pet > 0.8:
            col = c2
            z = 0.95 * sqrt(max(1 - ((pet - 1.0) / 0.24) ** 2, 0)) * (0.7 + 0.3 * cos(30 * atan2(ly, lx - 0.42)))
            w = 20
        if pet > 1.22:
            g = (lx if 0 > 1 else ly) * 14
            col = "#4a5a6a" if hexe < 0.84 else "#e9dfcb"
            u = floor(a * 11)
            z = 0.7 * sqrt(max(1 - ((a * 11 - u - 0.5) * 2 / 0.95) ** 2, 0)) * smoothstep(abs(hexe - 0.84), 0.01, 0.05)
            w = 30 + u
    edge = smoothstep(hexe, 0.995, 0.93)
    return z * edge, 1 + who * 1000 + k * 100 + w, t, col
k    = hook()
seen = k.height.smoothstep(0.06, 0.22)
r    = tile_random(k.id, seed=636).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=690)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=728)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=678)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.018, tile_size=0.5, base=surface(albedo=mix(mix("#2a2420", yarn, seen), "#e0d8c8", hair * fluffy * 0.45 * seen), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply * seen + 0.05 * fuzz + 0.03 * hair))
