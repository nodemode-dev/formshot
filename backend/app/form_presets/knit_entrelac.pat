# Entrelac knit, 26 cm across: blocks of stockinette leaning left and right so that they look plaited, plum, rose and grey tweed yarn
fluffy = 0.4       # loose fibres
puffed = 0.6       # how far the blocks bulge
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
yarns = ["#7a4560", "#c08390", "#8b8790", "#a35d6e"]
@pixel(units=8, out="height id ply color up")
def blocks(x, y):
    u, v = (x + y) / 2, (x - y) / 2
    i, j = floor(u), floor(v)
    a, b = u - i, v - j
    s = (i + j) % 2
    if s < 0.5:
        h, m, n, p = vee(a * 7, b * 9)
    if s > 0.5:
        h, m, n, p = vee(b * 7, a * 9)
    e = min(min(a, 1 - a), min(b, 1 - b))
    row = (i - j) % 8
    me = 1 + (i + j) % 8 + 8 * row
    return h, me * 100 + m + 7 * n, p, yarns[floor(rnd(floor((i - j) % 8 / 1), 1 * s, 31) * 3.99)], smoothstep(e, 0, 0.22) * (0.8 + 0.2 * (a if s > 0.5 else b))
k    = blocks()
r    = tile_random(k.id, seed=200).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=70)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=428)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=498)
yarn = k.color * (0.55 + 0.45 * k.up) * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.022, tile_size=0.26, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.35 * k.height + puffed * k.up + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
