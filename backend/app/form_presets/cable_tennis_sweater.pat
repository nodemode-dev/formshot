# Cricket sweater cable, 30 cm across: plain rope cables with narrow ribs between them, classic tennis and cricket jumper in ivory
fluffy = 0.25       # loose fibres
plump  = 0.7       # thickness of the ropes
way  = [[1.16, 1.84, 1.16, 1.84, 1.16, 1.84, 1.16], [1.84, 1.16, 1.84, 1.16, 1.84, 1.16, 1.84], [3.16, 3.84, 3.16, 3.84, 3.16, 3.84, 3.16], [3.84, 3.16, 3.84, 3.16, 3.84, 3.16, 3.84], [5.16, 5.84, 5.16, 5.84, 5.16, 5.84, 5.16], [5.84, 5.16, 5.84, 5.16, 5.84, 5.16, 5.84], [7.16, 7.84, 7.16, 7.84, 7.16, 7.84, 7.16], [7.84, 7.16, 7.84, 7.16, 7.84, 7.16, 7.84]]
over = [[1, -1, 1, -1, 1, -1], [-1, 1, -1, 1, -1, 1], [1, -1, 1, -1, 1, -1], [-1, 1, -1, 1, -1, 1], [1, -1, 1, -1, 1, -1], [-1, 1, -1, 1, -1, 1], [1, -1, 1, -1, 1, -1], [-1, 1, -1, 1, -1, 1]]
wide = [0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=8, out="height id ply shade")
def ropes(x, y):
    t = y * 6 / 8
    k = floor(t) % 6
    f = t - floor(t)
    e = f * f * (3 - 2 * f)
    g, a, b, s = vee(x * 5, y * 44 / 8)
    if a % 10 < 5:
        g = g if (a % 5 == 1 or a % 5 == 3) else 0.1 + 0.2 * g
    best, me, ply, up = 0.3 * (0.35 + 0.65 * g), 1 + a % 40 + 40 * (b % 44), s, 0.55 * g
    for n in range(8):
        go = way[n][k + 1] - way[n][k]
        c = way[n][k] + go * e
        steep = go * 6 * f * (1 - f) * 6 / 8
        for m in range(3):
            d = (x - c + (m - 1) * 8) / wide[n] / sqrt(1 + steep * steep)
            if abs(d) < 1:
                z = 0.45 + 0.24 * over[n][k] * sin(3.14159 * f) + 0.36 * sqrt(1 - d * d)
                if z > best:
                    h, i, j, p = vee((d + 1) * 1.0, y * 44 / 8)
                    best, me, ply, up = z + 0.13 * h, 2000 + n * 97 + (j % 44) + 40 * i, p, (0.35 + 0.65 * h) * (0.3 + 0.7 * sqrt(1 - d * d)) * (1 + 0.3 * over[n][k] * sin(3.14159 * f))
    return best, me, ply, up
k    = ropes()
r    = tile_random(k.id, seed=707).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=361)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=607)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=13)
lit  = 0.55 * k.shade + 0.45 * k.height.smoothstep(0.1, 1.0)
yarn = "#e4dcc6" * (0.4 + 0.55 * lit + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.034, tile_size=0.3, base=surface(albedo=mix(yarn, "#efe7d6", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=plump * k.height + 0.02 + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
