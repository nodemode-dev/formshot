# Granny stripe blanket, 30 cm across: rows of clustered trebles set in the gaps of the row below, seaside stripes in soft cotton
fluffy = 0.3       # loose fibres
sea = ["#e8dfca", "#e8dfca", "#7fb0ae", "#3e6f86", "#e8dfca", "#d98f6c", "#e2b95f", "#e8dfca", "#9cc0a4", "#7fb0ae", "#e8dfca", "#c9605a"]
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
@pixel(units=12, out="height id ply color")
def hook(x, y):
    x, y = (x + 0.3) % 12, (y + 0.5) % 12
    j = floor(y)
    t = 1 - (y - j) 
    o = 0.5 * (j % 2)
    g = x / 1.5 + o
    m = floor(g)
    f = (g - m - 0.5) / (0.28 + 0.2 * t)
    z, n, p = posts(f, t, 3)
    if abs(f) > 1:
        z = 0
    a, b, q = chain(x * 2, (t - 0.93) / 0.16)
    if a * 0.75 > z:
        z, p = a * 0.75, q
    return z, 1 + (m % 8) * 3 + n + 24 * j, p, sea[floor(j / 1) % 12]
k    = hook()
seen = k.height.smoothstep(0.06, 0.22)
r    = tile_random(k.id, seed=319).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=61)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=707)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=233)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.02, tile_size=0.3, base=surface(albedo=mix(mix("#2c2a2b", yarn, seen), "#e0d8c8", hair * fluffy * 0.45 * seen), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply * seen + 0.05 * fuzz + 0.03 * hair))
