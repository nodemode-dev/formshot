# Two by two rib knit, 14 cm across: springy cuff ribbing, two stitches stand out and two are sunk between, terracotta wool
fluffy = 0.3       # loose fibres
stretch = 0.25    # how far the ribs are pulled open
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=24, out="height id ply up")
def knit(x, y):
    q = y * 30 / 24
    z = smoothstep(cos(6.2832 * (x - 1) / 4), -0.75, 0.55)
    h, i, j, p = vee(x, q)
    return h, 1 + i % 24 + 24 * (j % 30), p, z
k    = knit()
r    = tile_random(k.id, seed=754).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=812)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=870)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=376)
yarn = "#c0694a" * (0.5 + 0.5 * k.up) * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.02, tile_size=0.14, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.3 * k.height + (1 - 0.6 * stretch) * k.up + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
