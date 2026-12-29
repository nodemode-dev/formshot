# Ditsy floral cotton, 30 cm across: tiny five-petal flowers on navy, printed on plain weave
washed = 0.3       # faded by washing
@pixel(units=12, out="color")
def print_(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    odd = (i + j) % 2
    a = atan2(py, px) + 6.2832 * rnd(i, j, 1)
    qx, qy = px - 0.3 * (rnd(i, j, 2) - 0.5), py - 0.3 * (rnd(i, j, 3) - 0.5)
    a = atan2(qy, qx) + 6.2832 * rnd(i, j, 1)
    r = hypot(qx, qy)
    c = "#243252"
    if r < 0.2 + 0.09 * abs(cos(2.5 * a)):
        c = "#e9dcd0"
        if rnd(i, j, 4) > 0.55:
            c = "#d9768a"
        if r < 0.08:
            c = "#e6b84a"
    elif abs(qx + qy) < 0.05 and r < 0.4:
        c = "#5f8a5c"
    return c
p    = print_()
@pixel(units=128, out="height up")
def threads(x, y):
    i, j = floor(x), floor(y)
    top = (i + j) % 2
    f = (x - i) * (1 - top) + (y - j) * top - 0.5
    return sqrt(max(1 - (f / 0.56) ** 2, 0)), top
th   = threads()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=3)
wrin = warp(fbm(freq=4, octaves=5, gain=0.5, mode="ridged", seed=4), amount=0.05, freq=3, octaves=3, seed=5)
ink  = mix(p.color.blur(0.0006), "#e6e1d6", (soft.smoothstep(0.35, 0.75) * 0.5 + (1 - th.up) * 0.2) * washed) * (0.72 + 0.2 * th.height + 0.25 * fuzz)
material(relief=0.006, tile_size=0.3, base=surface(albedo=ink, roughness=0.9, height=0.7 * wrin + 0.12 * th.height * (0.6 + 0.4 * th.up) + 0.05 * fuzz))
