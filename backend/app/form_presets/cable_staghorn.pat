# Staghorn cable, 26 cm across: antler cables branching from the middle in pairs, chestnut brown jumper knit
fluffy = 0.25       # loose fibres
plump  = 0.7       # thickness of the ropes
way  = [[1.34, 1.34, 0.88, 0.38, 0.38, 1.34, 1.34], [0.38, 0.38, 1.34, 1.34, 1.34, 0.88, 0.38], [1.66, 1.66, 2.12, 2.62, 2.62, 1.66, 1.66], [2.62, 2.62, 1.66, 1.66, 1.66, 2.12, 2.62], [4.34, 4.34, 3.88, 3.38, 3.38, 4.34, 4.34], [3.38, 3.38, 4.34, 4.34, 4.34, 3.88, 3.38], [4.66, 4.66, 5.12, 5.62, 5.62, 4.66, 4.66], [5.62, 5.62, 4.66, 4.66, 4.66, 5.12, 5.62]]
over = [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]
wide = [0.3, 0.3, 0.3, 0.3, 0.3, 0.3, 0.3, 0.3]
low  = [[1, 0, 0, 0, 1, 1, 1], [0, 1, 1, 1, 0, 0, 0], [1, 0, 0, 0, 1, 1, 1], [0, 1, 1, 1, 0, 0, 0], [1, 0, 0, 0, 1, 1, 1], [0, 1, 1, 1, 0, 0, 0], [1, 0, 0, 0, 1, 1, 1], [0, 1, 1, 1, 0, 0, 0]]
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
@pixel(units=6, out="height id ply shade")
def ropes(x, y):
    t = y * 6 / 6
    k = floor(t) % 6
    f = t - floor(t)
    e = f * f * (3 - 2 * f)
    g, a, b, s = purl(x * 5, y * 32 / 6)
    best, me, ply, up = 0.3 * (0.35 + 0.65 * g), 1 + a % 30 + 30 * (b % 32), s, 0.55 * g
    for n in range(8):
        go = way[n][k + 1] - way[n][k]
        c = way[n][k] + go * e
        steep = go * 6 * f * (1 - f) * 6 / 6
        for m in range(3):
            d = (x - c + (m - 1) * 6) / wide[n] / sqrt(1 + steep * steep) / max(1 - mix(low[n][k], low[n][k + 1], f), 0.001)
            if abs(d) < 1:
                z = 0.45 + 0.24 * over[n][k] * sin(3.14159 * f) + 0.36 * sqrt(1 - d * d) - 0.12 * mix(low[n][k], low[n][k + 1], f)
                if z > best:
                    h, i, j, p = vee((d + 1) * 1.0, y * 32 / 6)
                    best, me, ply, up = z + 0.13 * h, 2000 + n * 97 + (j % 32) + 40 * i, p, (0.35 + 0.65 * h) * (0.3 + 0.7 * sqrt(1 - d * d)) * (1 + 0.3 * over[n][k] * sin(3.14159 * f))
    return best, me, ply, up
k    = ropes()
r    = tile_random(k.id, seed=710).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=408)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=178)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=76)
lit  = 0.55 * k.shade + 0.45 * k.height.smoothstep(0.1, 1.0)
yarn = "#7c4f35" * (0.4 + 0.55 * lit + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.034, tile_size=0.26, base=surface(albedo=mix(yarn, "#efe7d6", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=plump * k.height + 0.02 + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
