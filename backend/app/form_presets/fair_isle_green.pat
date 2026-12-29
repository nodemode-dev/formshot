# Fair Isle knit, 24 cm across: bands of diamonds and zigzags in moss, cream and gold
fluffy = 0.3       # loose fibres
@pixel(units=48, out="height id color lift")
def knit(x, y):
    i = floor(x)
    a = x - i - 0.5
    u = abs(a) * 2
    v = y - 0.75 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.56) ** 2, 0)) * (0.5 + 0.5 * sqrt(max(1 - ((u - 0.5) / 0.56) ** 2, 0)))
    jj = (j + 2 * 48) % 48
    lift = 0
    k = jj % 24
    p = i % 12
    q = abs(p - 5.5)
    col = "#e2d8bf"
    if k < 11:
        d = q + abs(k - 5) * 1.0
        if d < 5.6 and d > 2.6 or d < 1.6:
            col = "#47593a"
    elif k == 12 or k == 22:
        col = "#c2913a"
    elif k > 13 and k < 21:
        z = abs((i % 6) - 2.5) + 14
        if k - z >= 0 and k - z < 2.6:
            col = "#47593a"
        elif k - z >= 2.6 and k - z < 4:
            col = "#c2913a"
    return h, 1 + i + 48 * jj, col, lift
k    = knit()
r    = tile_random(k.id, seed=1).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=3)
yarn = k.color * (0.5 + 0.38 * k.height + 0.32 * fuzz + 0.12 * r) * (1 - 0.35 * (0 - k.lift).clamp())
material(relief=0.011, tile_size=0.24, base=surface(albedo=mix(yarn, "#d9d2c4", hair * fluffy * 0.5), roughness=0.93, height=0.5 + 0.35 * k.lift + 0.42 * k.height + 0.06 * fuzz + 0.04 * hair))
