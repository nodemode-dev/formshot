# Crochet shell stitch, 24 cm across: solid scallops of seven stitches overlapping like fish scales, bands of plum, rose and cream
fluffy = 0.3       # loose fibres
tone = ["#7b3a57", "#a8566f", "#cf8b96", "#e7cbbf", "#efe4d2", "#cf8b96", "#7b3a57", "#5a3352"]
@helper
def posts(f, t, n):
    g = (f + 1) * 0.5 * n
    m = clamp(floor(g), 0, n - 1)
    u = (g - m - 0.5) * 2
    body = sqrt(max(1 - (u / 0.95) ** 2, 0))
    return body * smoothstep(t, 0.0, 0.14) * smoothstep(t, 1.03, 0.9), m, sin(9 * t + 2.4 * u + 2 * m)
@pixel(units=6, out="height id ply color")
def hook(x, y):
    x, y = (x + 0.2) % 6, (y + 0.3) % 6
    best, me, ply, col = 0, 0, 0, "#4a3040"
    for m in range(3):
        j = floor(y * 1.3334) + m
        o = 0.5 * (j % 2)
        i = floor(x - o)
        dx, dy = x - i - o - 0.5, (j + 0.55 - y * 1.3334) / 1.3334
        r, a = hypot(dx, dy) / 0.62, atan2(dy, dx)
        if r < 1 and dy > -0.12:
            f = (a - 1.5708) / 1.75
            z, n, p = posts(clamp(f, -1, 1), r, 7)
            z = z * (0.5 + 0.35 * r) + 0.2 * (2 - m) / 2 + 0.1
            if r > 0.86:
                z = z * 0.6 + 0.35 * (0.7 + 0.3 * cos(18 * a))
            best, me, ply, col = z, 1 + (i % 6) + 6 * (j % 8) + 60 * n, p, tone[j % 8]
            break
    return best, me, ply, col
k    = hook()
r    = tile_random(k.id, seed=619).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=113)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=743)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=709)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.018, tile_size=0.24, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
