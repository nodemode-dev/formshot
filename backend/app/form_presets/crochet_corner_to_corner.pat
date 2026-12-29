# Corner-to-corner crochet, 50 cm across: pixel hearts made of little stitch blocks that turn from upright to level, graph blanket in grey and strawberry
fluffy = 0.3       # loose fibres
heart = [[int(c) for c in r] for r in "000000000000 000110011000 001111111100 011111111110 011111111110 011111111110 001111111100 000111111000 000011110000 000001100000 000000000000 000000000000".split()]
@helper
def posts(f, t, n):
    g = (f + 1) * 0.5 * n
    m = clamp(floor(g), 0, n - 1)
    u = (g - m - 0.5) * 2
    body = sqrt(max(1 - (u / 0.95) ** 2, 0))
    return body * smoothstep(t, 0.0, 0.14) * smoothstep(t, 1.03, 0.9), m, sin(9 * t + 2.4 * u + 2 * m)
@pixel(units=24, out="height id ply color")
def hook(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    s = (i + j) % 2
    f, t = (a, b) if s < 1 else (b, a)
    z, m, p = posts(clamp(f / 0.47, -1, 1), clamp(t + 0.5, 0, 1), 3)
    e = max(abs(a), abs(b))
    on = heart[(j + 0) % 12][i % 12]
    swap = (floor(i / 12) + floor(j / 12)) % 2
    col = "#8d9096"
    if on > 0:
        col = "#c8475b" if swap < 1 else "#ecdccb"
    return z * (0.75 + 0.25 * cos(3.14159 * t)) * smoothstep(e, 0.5, 0.44), 1 + i + 24 * j + 600 * m, p, col
k    = hook()
r    = tile_random(k.id, seed=823).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=37)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=251)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=193)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.014, tile_size=0.5, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
