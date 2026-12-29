# Granny square blanket, 45 cm across: crocheted squares worked in rounds of three-stitch clusters, each in other colours, joined with black wool
fluffy = 0.3       # loose fibres
wools = ["#c4483f", "#e0a63c", "#3f7f7a", "#7d5a94", "#e6dcc4", "#d27a92", "#6d8f4a", "#e8c65a"]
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
@pixel(units=3, out="height id ply color")
def hook(x, y):
    i, j = floor(x), floor(y)
    dx, dy = x - i - 0.5, y - j - 0.5
    e = max(abs(dx), abs(dy)) * 2 * 4.6
    s = dx * 9.2 if abs(dy) > abs(dx) else dy * 9.2
    side = 0 if abs(dy) > abs(dx) else 1
    k = floor(e)
    t = e - k
    who = (i % 3) + 3 * (j % 3)
    c = floor(rnd(who, k, 53) * 7.99)
    if k == 0:
        c = 7
    col = wools[c] if k < 4 else "#2b2a2f"
    off = 0.5 * ((k + 1) % 2)
    g = s / 2 + off
    m = floor(g)
    f = (g - m - 0.5) / (0.27 + 0.17 * t)
    z, n, p = posts(f, t * 0.95 + 0.02, 3)
    if abs(f) > 1:
        z = 0
    if k == 0:
        r = hypot(dx, dy) * 9.2
        z, n, p = sqrt(max(1 - ((r - 0.62) / 0.34) ** 2, 0)) * (0.7 + 0.3 * sin(12 * atan2(dy, dx))), 0, sin(20 * r)
    a, b, q = chain(s * 1.6, (t - 0.9) / 0.2)
    if a * 0.8 > z and k > 0:
        z, p = a * 0.8, q
    return z, 1 + who * 500 + k * 100 + side * 50 + (m + 12) * 3 + n, p, col
k    = hook()
seen = k.height.smoothstep(0.06, 0.22)
r    = tile_random(k.id, seed=486).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=72)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=162)
hair = scratches(count=900, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=76)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.022, tile_size=0.45, base=surface(albedo=mix(mix("#1f1d20", yarn, seen), "#e0d8c8", hair * fluffy * 0.45 * seen), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply * seen + 0.05 * fuzz + 0.03 * hair))
