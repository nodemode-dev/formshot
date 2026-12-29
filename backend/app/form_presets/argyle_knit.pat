# Argyle knit, 24 cm across: diamonds in navy and camel on cream with thin crossing lines, every stitch drawn
@pixel(units=48, out="height id color")
def argyle(x, y):
    i = floor(x)
    a = x - i - 0.5
    u = abs(a) * 2
    v = y - 0.75 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.56) ** 2, 0)) * (0.5 + 0.5 * sqrt(max(1 - ((u - 0.5) / 0.56) ** 2, 0)))
    jj = (j + 96) % 48
    p, q = abs((i % 24) - 11.5) / 12, abs((jj % 24) - 11.5) / 12
    col = "#e4d9c0"
    if p + q < 1:
        col = "#24355a"
        if (floor(i / 24) + floor(jj / 24)) % 2 > 0.5:
            col = "#b98a4e"
    d1, d2 = (i + jj + 12) % 24, (i - jj + 60) % 24
    if d1 == 0 or d2 == 0:
        col = "#8e2f2f"
    return h, 1 + i + 48 * jj, col
k    = argyle()
r    = tile_random(k.id, seed=1).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
pill_ = 0.3        # loose fibres
hair = scratches(count=700, length=(0.01, 0.04), width=0.0009, angle_spread=180, curve=1.0, seed=3)
material(relief=0.011, tile_size=0.24, base=surface(albedo=mix(k.color * (0.55 + 0.35 * k.height + 0.3 * fuzz + 0.1 * r), "#d9d2c4", hair * pill_ * 0.6), roughness=0.93, height=0.85 * k.height + 0.1 * fuzz + 0.05 * hair))
