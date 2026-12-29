# Twisted stitch lattice, 20 cm across: fine travelling stitches cross in small lozenges, alpine stocking knit in dark teal
fluffy = 0.25       # loose fibres
plump  = 0.6       # thickness of the ropes
way  = [[1, 0.75, 0.5, 0.25, 0, -0.25, -0.5, -0.75, -1], [0, 0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2], [3, 2.75, 2.5, 2.25, 2, 1.75, 1.5, 1.25, 1], [2, 2.25, 2.5, 2.75, 3, 3.25, 3.5, 3.75, 4], [5, 4.75, 4.5, 4.25, 4, 3.75, 3.5, 3.25, 3], [4, 4.25, 4.5, 4.75, 5, 5.25, 5.5, 5.75, 6], [7, 6.75, 6.5, 6.25, 6, 5.75, 5.5, 5.25, 5], [6, 6.25, 6.5, 6.75, 7, 7.25, 7.5, 7.75, 8]]
over = [[1, -1, 1, -1, 1, -1, 1, -1], [-1, 1, -1, 1, -1, 1, -1, 1], [1, -1, 1, -1, 1, -1, 1, -1], [-1, 1, -1, 1, -1, 1, -1, 1], [1, -1, 1, -1, 1, -1, 1, -1], [-1, 1, -1, 1, -1, 1, -1, 1], [1, -1, 1, -1, 1, -1, 1, -1], [-1, 1, -1, 1, -1, 1, -1, 1]]
wide = [0.17, 0.17, 0.17, 0.17, 0.17, 0.17, 0.17, 0.17]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@helper
def purl(x, y):
    i = floor(x)
    b = y - 0.13 * cos(6.2832 * x)
    j = floor(b)
    f = b - j - 0.5
    return sqrt(max(1 - (f / 0.5) ** 2, 0)) * (0.62 + 0.38 * cos(6.2832 * (x - i - 0.5))), i, j, sin(6.2832 * (2 * x + 0.9 * f))
@pixel(units=8, out="height id ply shade")
def ropes(x, y):
    t = y * 8 / 8
    k = floor(t) % 8
    f = t - floor(t)
    e = f * f * (3 - 2 * f)
    g, a, b, s = purl(x * 5, y * 48 / 8)
    best, me, ply, up = 0.3 * (0.35 + 0.65 * g), 1 + a % 40 + 40 * (b % 48), s, 0.55 * g
    for n in range(8):
        go = way[n][k + 1] - way[n][k]
        c = way[n][k] + go * e
        steep = go * 6 * f * (1 - f) * 8 / 8
        for m in range(3):
            d = (x - c + (m - 1) * 8) / wide[n] / sqrt(1 + steep * steep)
            if abs(d) < 1:
                z = 0.45 + 0.24 * over[n][k] * sin(3.14159 * f) + 0.36 * sqrt(1 - d * d)
                if z > best:
                    h, i, j, p = vee((d + 1) * 0.5, y * 48 / 8)
                    best, me, ply, up = z + 0.13 * h, 2000 + n * 97 + (j % 48) + 40 * i, p, (0.35 + 0.65 * h) * (0.3 + 0.7 * sqrt(1 - d * d)) * (1 + 0.3 * over[n][k] * sin(3.14159 * f))
    return best, me, ply, up
k    = ropes()
r    = tile_random(k.id, seed=882).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=636)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=166)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=136)
lit  = 0.55 * k.shade + 0.45 * k.height.smoothstep(0.1, 1.0)
yarn = "#2f6266" * (0.4 + 0.55 * lit + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.017, tile_size=0.2, base=surface(albedo=mix(yarn, "#efe7d6", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=plump * k.height + 0.02 + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
