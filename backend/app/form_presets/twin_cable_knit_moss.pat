# Twin cable knit, 20 cm across: paired ropes twisting on moss green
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
    col = "#6e7748"
    m = x % 12
    s = 1.7 * sin(6.2832 * y / 12)
    c1, c2 = 1 - ((m - 6 - s) / 1.7) ** 2, 1 - ((m - 6 + s) / 1.7) ** 2
    front = cos(6.2832 * y / 12) > 0
    lift = max(max(c1 - 0.35 * (1 - front), c2 - 0.35 * front), 0) * 2 - 0.7
    return h, 1 + i + 48 * jj, col, lift
k    = knit()
r    = tile_random(k.id, seed=1).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=3)
yarn = k.color * (0.5 + 0.38 * k.height + 0.32 * fuzz + 0.12 * r) * (1 - 0.35 * (0 - k.lift).clamp())
material(relief=0.018, tile_size=0.2, base=surface(albedo=mix(yarn, "#d9d2c4", hair * fluffy * 0.5), roughness=0.93, height=0.5 + 0.35 * k.lift + 0.42 * k.height + 0.06 * fuzz + 0.04 * hair))
