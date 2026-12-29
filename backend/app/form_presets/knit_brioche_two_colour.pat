# Two-colour brioche knit, 16 cm across: plump upright columns in rust with pale grey-blue yarn in the furrows, reversible brioche scarf
fluffy = 0.4       # loose fibres
plump  = 0.8       # how full the columns are
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=20, out="height id ply color")
def brioche(x, y):
    q = y * 0.75
    c = floor(x / 2)
    a = x / 2 - c
    if a < 0.66:
        h, i, j, p = vee(a / 0.66, q)
        return 0.38 + 0.62 * h * (0.6 + 0.4 * sin(3.14159 * a / 0.66)), 1 + c % 10 + 10 * (j % 15), p, "#b4552c"
    b = (a - 0.66) / 0.34
    v = q + 0.5 + 0.35 * abs(b - 0.5)
    j = floor(v)
    f = v - j - 0.5
    g = sqrt(max(1 - (f / 0.42) ** 2, 0))
    return 0.34 * g, 300 + c % 10 + 10 * (j % 15), sin(9 * b + 5 * f), "#a9b6bd"
k    = brioche()
r    = tile_random(k.id, seed=406).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=440)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=226)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=300)
yarn = k.color * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.022, tile_size=0.16, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=(0.3 + 0.7 * plump) * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
