# Dropped stitch knit, 20 cm across: columns let down on purpose, long loose rungs between bands of stockinette, breezy linen and cotton in clay
fluffy = 0.2       # loose fibres
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=24, out="height id ply on")
def drops(x, y):
    x, y = (x + 2.4) % 24, (y + 0.3) % 24
    q = y * 1.25
    c = floor(x / 8)
    a = x - 8 * c
    edge = 4.6 + 0.35 * sin(6.2832 * y / 8 + 2 * c) + 0.25 * sin(6.2832 * y / 3)
    if a < edge:
        h, i, j, p = vee(a / edge * 4, q)
        near = min(a, edge - a)
        return (0.45 + 0.55 * h) * (0.75 + 0.25 * smoothstep(near, 0, 0.6)), 1 + c * 4 + i + 12 * (j % 30), p, 1
    t = (a - edge) / (8 - edge)
    best, me, on = 0, 0, 0
    for n in range(3):
        j = floor(q) + n - 1
        w = j % 30
        sag = (rnd(c, w, 12) - 0.5) * 0.9 * sin(3.14159 * t) + 0.35 * sin(6.2832 * t + 6 * rnd(c, w, 14)) * sin(3.14159 * t)
        d = abs(q - j - 0.5 - sag) / 0.2
        if d < 1:
            z = 0.2 + 0.3 * sqrt(1 - d * d) + 0.1 * rnd(c, w, 15)
            if z > best:
                best, me, on = z, 900 + w + 30 * c, 1
    return best, me, sin(20 * t), on
k    = drops()
r    = tile_random(k.id, seed=809).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=355)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=333)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=479)
yarn = "#bb7f62" * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.015, tile_size=0.2, base=surface(albedo=mix(mix("#3b2f29", yarn, k.on), "#e0d8c8", hair * fluffy * 0.45 * k.on), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair, opacity=k.on))
