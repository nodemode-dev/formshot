# Hexagon crochet blanket, 50 cm across: six-sided motifs in rounds of clusters with bright hearts, joined in cream like honeycomb
fluffy = 0.3       # loose fibres
wools = ["#d1604d", "#e9b44c", "#5b8e7d", "#8c6bb1", "#c94f7c", "#4f7cac", "#9fb35a"]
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
@helper
def chain(s, d):
    i = floor(s)
    a = s - i - 0.5 + 0.55 * abs(d)
    q = 1 - (a / 0.6) ** 2 - (abs(d) - 0.5) ** 2 / 0.3
    return sqrt(max(q, 0)), i, sin(6 * a + 5 * d)
@pixel(units=5, out="height id ply color")
def hook(x, y):
    p, q, i, j = hexa(x, y)
    a = atan2(q, p)
    k = round(a / 1.0472)
    c = a - k * 1.0472
    r = hypot(p, q)
    e, s = r * cos(c) * 2 * 4.2, r * sin(c) * 2 * 4.2
    n = min(floor(e), 3)
    t = e - n if n < 3 else (e - 3) / 1.2
    who = i + 5 * j
    col = wools[floor(rnd(who, n, 87) * 6.99)] if n < 3 else "#e8dec8"
    pitch = 1.0
    g = s / 1.18 + 0.5 * ((n + 1) % 2)
    m = floor(g)
    f = (g - m - 0.5) / (0.3 + 0.18 * t)
    z, w, ply = posts(clamp(f, -1, 1), clamp(t, 0, 1) * 0.96 + 0.02, 3)
    if abs(f) > 1:
        z = 0
    if n == 0:
        z, w, ply = sqrt(max(1 - ((e - 0.6) / 0.42) ** 2, 0)) * (0.72 + 0.28 * sin(12 * a)), 0, sin(12 * a)
    h, u, v = chain(s * 2.2, (t - 0.92) / 0.18)
    if 0.8 * h > z:
        z, ply = 0.8 * h, v
    return z, 1 + who * 300 + n * 60 + (k + 3) * 8 + (m + 3), ply, col
k    = hook()
seen = k.height.smoothstep(0.06, 0.22)
r    = tile_random(k.id, seed=526).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=112)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=666)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=260)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.018, tile_size=0.5, base=surface(albedo=mix(mix("#2a2420", yarn, seen), "#e0d8c8", hair * fluffy * 0.45 * seen), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply * seen + 0.05 * fuzz + 0.03 * hair))
