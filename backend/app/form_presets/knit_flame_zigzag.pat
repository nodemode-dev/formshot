# Flame zigzag knit, 30 cm across: sharp waves of many colours that shimmer into one another, fine rippled knit dress in coral, violet and lime
fluffy = 0.3       # loose fibres
wash   = 0.12       # faded in the wash
tone = ["#d8644f", "#efc29a", "#5b3f6e", "#c9417a", "#a9b04f", "#2f5f6b", "#e9dcc3", "#8a2f45"]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=48, out="height id ply color")
def knit(x, y):
    q = y * 64 / 48
    q = q + 5.0 * abs((x % 12) / 6 - 1)
    h, i, j, p = vee(x, q)
    i, j = i % 48, j % 64
    s = floor(j / 2) % 16
    c = floor(rnd(s, 3, 41) * 7.99)
    d = floor(rnd(s, 5, 43) * 7.99)
    col = tone[c] if (floor(i / 2) + j) % 4 < 2 else tone[d]
    return h, 1 + i + 48 * j, p, col
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=128).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=814)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=660)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=26)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.012, tile_size=0.3, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
