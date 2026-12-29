# Bobble crochet, 20 cm across: fat round bobbles in every other row between rows of short stitches, marigold and cream cushion cover
fluffy = 0.3       # loose fibres
@helper
def chain(s, d):
    i = floor(s)
    a = s - i - 0.5 + 0.55 * abs(d)
    q = 1 - (a / 0.6) ** 2 - (abs(d) - 0.5) ** 2 / 0.3
    return sqrt(max(q, 0)), i, sin(6 * a + 5 * d)
@pixel(units=12, out="height id ply color")
def hook(x, y):
    j = floor(y / 2)
    b = y - 2 * j
    o = 0.75 * (j % 2)
    i = floor((x - o) / 1.5)
    dx, dy = (x - o - 1.5 * i - 0.75) / 0.74, (b - 0.8) / 0.76
    r = dx * dx + dy * dy
    col = "#e2a03a" if (j % 3) != 2 else "#c8623a"
    if r < 1:
        z = sqrt(1 - r)
        u = dx / (0.35 + 0.65 * sqrt(max(1 - dy * dy, 0)))
        g = (u + 1) * 2.5
        w = abs(g - floor(g) - 0.5) * 2
        return 0.3 + 0.55 * z + 0.15 * sqrt(1 - w * w) * z, 1 + (i % 8) + 8 * j + 100 * floor(g), sin(9 * dy + 3 * w), col
    c = 1.0 * (b > 1.5) 
    s, m, p = chain(x * 1.0 + 0.5 * c, (b - 1.77) / 0.24)
    s2, m2, p2 = chain(x * 1.5 + 0.25, ((b * 2.5) % 1 - 0.5) / 0.5)
    if s > 0.05:
        return 0.42 * s, 3000 + m % 12 + 12 * j, p, "#ebe2cf"
    return 0.26 * s2, 4000 + m2 % 18 + 18 * floor(y * 1.25), p2, "#d9cdb4"
k    = hook()
r    = tile_random(k.id, seed=525).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=847)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=809)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=515)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.026, tile_size=0.2, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
