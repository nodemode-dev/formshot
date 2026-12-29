# Trinity stitch knit, 16 cm across: blackberry stitch, round clusters of three loops in offset rows, soft lilac mohair blend
fluffy = 0.6       # loose fibres
@pixel(units=8, out="height id ply")
def berry(x, y):
    best, me, ply = 0, 0, 0
    for m in range(3):
        for n in range(3):
            j = floor(y) + m - 1
            o = 0.5 * (j % 2)
            i = floor(x - o) + n - 1
            for s in range(3):
                a = 2.0944 * s - 1.5708
                dx, dy = x - i - o - 0.5 - 0.21 * cos(a), y - j - 0.5 - 0.24 * sin(a)
                q = 1 - (hypot(dx, dy) / 0.33) ** 2
                if q > 0:
                    z = sqrt(q) * (0.8 + 0.1 * s)
                    if z > best:
                        best, me, ply = z, 1 + i % 8 + 8 * (j % 8) + 100 * s, sin(22 * (dx * cos(a + 0.8) + dy * sin(a + 0.8)))
    return best, me, ply
k    = berry()
r    = tile_random(k.id, seed=672).value
fuzz = fbm(freq=150, octaves=5, gain=1.0, seed=14)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=580)
hair = scratches(count=1100, length=(0.02, 0.07), width=0.0009, angle_spread=180, curve=1.0, seed=762)
yarn = "#a594bd" * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.022, tile_size=0.16, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
