# Crocodile stitch crochet, 28 cm across: overlapping three-dimensional scales of ribbed stitches, dragon shawl in jade shading to lime
fluffy = 0.3       # loose fibres
@helper
def posts(f, t, n):
    g = (f + 1) * 0.5 * n
    m = clamp(floor(g), 0, n - 1)
    u = (g - m - 0.5) * 2
    body = sqrt(max(1 - (u / 0.95) ** 2, 0))
    return body * smoothstep(t, 0.0, 0.14) * smoothstep(t, 1.03, 0.9), m, sin(9 * t + 2.4 * u + 2 * m)
@pixel(units=6, out="height id ply color")
def hook(x, y):
    best, me, ply, col = 0, 0, 0, "#1f3a34"
    for m in range(3):
        j = floor(y * 1.3334 + 0.4) - 2 + m
        for n in range(2):
            o = 0.5 * (j % 2)
            i = floor(x - o + 0.5) - n
            dx, dy = x - i - o - 0.5, y * 1.3334 - j
            r = hypot(dx / 0.56, (dy - 0.55) / (1.25 if dy > 0.55 else 0.9))
            if r < 1:
                a = atan2(dx, max(dy + 0.35, 0.01)) / 0.85
                z, w, p = posts(clamp(a, -1, 1), 0.5, 9)
                rim = smoothstep(r, 0.84, 0.92)
                z = 0.2 + 0.26 * (1 - dy / 1.8) + 0.34 * r * r + 0.14 * (z * (1 - rim) + rim * (0.7 + 0.3 * cos(26 * a)))
                if r < 1:
                    best, me, ply, col = z, 1 + i % 6 + 6 * (j % 8) + 60 * w, p, mix("#2f7f6a", "#a9c069", 0.5 + 0.5 * sin(6.2832 * (j % 8) / 8) + 0.15 * r)
    return best, me, ply, col
k    = hook()
r    = tile_random(k.id, seed=197).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=535)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=385)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=427)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.04, tile_size=0.28, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
