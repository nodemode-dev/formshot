# Fair Isle knit, 24 cm across: bands of rings, seeds and little peaks in charcoal and grey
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
    k, p = jj % 24, i % 8
    col = "#d2cfc9"
    if k < 8:
        if abs(p - 3.5) < 4 - abs(k - 3.5) * 1 and (abs(p - 3.5) > 1.6 or abs(k - 3.5) > 1.6):
            col = "#3c3c3f"
    elif k > 9 and k < 15:
        col = "#87868a"
        if (i + jj) % 2 > 0.5 and k > 10 and k < 14:
            col = "#d2cfc9"
    elif k > 16 and k < 23 and abs((i % 12) - 5.5) < k - 16:
        col = "#3c3c3f"
    return h, 1 + i + 48 * jj, col, lift
k    = knit()
r    = tile_random(k.id, seed=1).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=3)
yarn = k.color * (0.5 + 0.38 * k.height + 0.32 * fuzz + 0.12 * r) * (1 - 0.35 * (0 - k.lift).clamp())
material(relief=0.011, tile_size=0.24, base=surface(albedo=mix(yarn, "#d9d2c4", hair * fluffy * 0.5), roughness=0.93, height=0.5 + 0.35 * k.lift + 0.42 * k.height + 0.06 * fuzz + 0.04 * hair))
