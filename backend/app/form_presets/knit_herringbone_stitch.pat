# Herringbone stitch knit, 14 cm across: dense fabric of long slanted legs that overlap and turn direction every row, bottle green wool
fluffy = 0.3       # loose fibres
@pixel(units=12, out="height id ply")
def slant(x, y):
    x, y = (x + 0.3) % 12, (y + 0.5) % 12
    j = floor(y)
    b = y - j
    s = 1 - 2 * (j % 2)
    best, me, ply = 0, 0, 0
    for n in range(4):
        u = x - s * b * 1.4
        i = floor(u) + n - 1
        d = (u - i - 0.5) / 0.8
        w = 0.42 + 0.5 * sin(3.14159 * b)
        q = 1 - (d / w) ** 2
        if q > 0:
            z = sqrt(q) * 0.55 * (0.5 + 0.5 * sin(3.14159 * b)) + 0.45 * (0.5 + 0.5 * s * d)
            if z > best:
                best, me, ply = z, 1 + i % 12 + 12 * j, sin(7 * d + 9 * b)
    return best, me, ply
k    = slant()
r    = tile_random(k.id, seed=203).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=545)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=551)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=789)
yarn = "#3f6d55" * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.014, tile_size=0.14, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
