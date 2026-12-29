# Fair Isle knit, 24 cm across: bands of eight-armed crosses and slanting bars in moss, cream and gold, cream and gold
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
    k, p, q = jj % 24, i % 16, abs(i % 16 - 7.5)
    col = "#e2d8bf"
    if k < 14:
        d = abs(k - 6.5)
        if abs(q - d) < 1 or q < 1 or d < 1:
            col = "#47593a"
        if q + d < 2:
            col = "#c2913a"
    elif k == 15 or k == 23:
        col = "#47593a"
    elif k > 16 and k < 22 and (i + k) % 4 < 2:
        col = "#c2913a"
    return h, 1 + i + 48 * jj, col, lift
k    = knit()
r    = tile_random(k.id, seed=1).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=3)
yarn = k.color * (0.5 + 0.38 * k.height + 0.32 * fuzz + 0.12 * r) * (1 - 0.35 * (0 - k.lift).clamp())
material(relief=0.011, tile_size=0.24, base=surface(albedo=mix(yarn, "#d9d2c4", hair * fluffy * 0.5), roughness=0.93, height=0.5 + 0.35 * k.lift + 0.42 * k.height + 0.06 * fuzz + 0.04 * hair))
