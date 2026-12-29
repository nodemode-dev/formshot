# Aran sampler knit, 36 cm across: fisherman sweater front, braids, rope cables and an open diamond with bobbles side by side in natural cream
fluffy = 0.25       # loose fibres
plump  = 0.7       # thickness of the ropes
way  = [[0.4, 0.95, 1.5, 1.5, 0.95, 0.4, 0.4], [0.95, 0.4, 0.4, 0.95, 1.5, 1.5, 0.95], [1.5, 1.5, 0.95, 0.4, 0.4, 0.95, 1.5], [1.96, 2.44, 2.44, 1.96, 1.96, 2.44, 2.44], [2.44, 1.96, 1.96, 2.44, 2.44, 1.96, 1.96], [3.87, 3.53667, 3.20333, 2.87, 3.20333, 3.53667, 3.87], [4.13, 4.46333, 4.79667, 5.13, 4.79667, 4.46333, 4.13], [5.56, 6.04, 6.04, 5.56, 5.56, 6.04, 6.04], [6.04, 5.56, 5.56, 6.04, 6.04, 5.56, 5.56], [6.5, 7.05, 7.6, 7.6, 7.05, 6.5, 6.5], [7.05, 6.5, 6.5, 7.05, 7.6, 7.6, 7.05], [7.6, 7.6, 7.05, 6.5, 6.5, 7.05, 7.6]]
over = [[1, -1, 0, 1, -1, 0], [-1, 0, 1, -1, 0, 1], [0, 1, -1, 0, 1, -1], [1, 0, -1, 0, 1, 0], [-1, 0, 1, 0, -1, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [-1, 0, 1, 0, -1, 0], [1, 0, -1, 0, 1, 0], [1, -1, 0, 1, -1, 0], [-1, 0, 1, -1, 0, 1], [0, 1, -1, 0, 1, -1]]
wide = [0.33, 0.33, 0.33, 0.27, 0.27, 0.2, 0.2, 0.27, 0.27, 0.33, 0.33, 0.33]
knobs = [[4, 3.2], [3.45, 4], [4.55, 4], [4, 4.8]]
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
    t = y * 6 / 8
    k = floor(t) % 6
    f = t - floor(t)
    e = f * f * (3 - 2 * f)
    g, a, b, s = purl(x * 5, y * 40 / 8)
    best, me, ply, up = 0.3 * (0.35 + 0.65 * g), 1 + a % 40 + 40 * (b % 40), s, 0.55 * g
    for n in range(12):
        go = way[n][k + 1] - way[n][k]
        c = way[n][k] + go * e
        steep = go * 6 * f * (1 - f) * 6 / 8
        for m in range(3):
            d = (x - c + (m - 1) * 8) / wide[n] / sqrt(1 + steep * steep)
            if abs(d) < 1:
                z = 0.45 + 0.24 * over[n][k] * sin(3.14159 * f) + 0.36 * sqrt(1 - d * d)
                if z > best:
                    h, i, j, p = vee((d + 1) * 1.0, y * 40 / 8)
                    best, me, ply, up = z + 0.13 * h, 2000 + n * 97 + (j % 40) + 40 * i, p, (0.35 + 0.65 * h) * (0.3 + 0.7 * sqrt(1 - d * d)) * (1 + 0.3 * over[n][k] * sin(3.14159 * f))
    for (bx, by) in knobs:
        dx, dy = x - bx, y - by
        dx, dy = dx - 8 * round(dx / 8), dy - 8 * round(dy / 8)
        d = hypot(dx, dy) / 0.3
        if d < 1:
            q = 0.42 + 0.6 * sqrt(1 - d * d)
            if q > best:
                sg, si, sj, sp = vee(dx * 5 + 0.5, dy * 5)
                best, me, ply, up = q + 0.12 * sg, 900 + bx * 7 + by * 3, sp, 0.55 + 0.45 * sg
    return best, me, ply, up
k    = ropes()
r    = tile_random(k.id, seed=286).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=400)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=186)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=436)
lit  = 0.55 * k.shade + 0.45 * k.height.smoothstep(0.1, 1.0)
yarn = "#e0d3b8" * (0.4 + 0.55 * lit + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.036, tile_size=0.36, base=surface(albedo=mix(yarn, "#efe7d6", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=plump * k.height + 0.02 + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
