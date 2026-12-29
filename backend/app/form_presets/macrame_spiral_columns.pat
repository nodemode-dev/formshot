# Spiral macrame, 30 cm across: half knots worked in one direction so that the cords wind up like a staircase, hanging columns with loose threads between
fluffy = 0.4       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
@pixel(units=8, out="height id ply")
def spiral(x, y):
    best, me, ply = 0, 0, 0
    i = floor(x / 2)
    a = x - 2 * i - 1
    if abs(a) < 0.78:
        for n in range(3):
            v = y * 1.625 + 0.8 * a + 0.4 * i * 2
            j = floor(v) + n - 1
            tw = 6.2832 * ((j + 0.5) / 13 * 2)
            f = (v - j - 0.5) / 0.62
            e = 1 - (a / 0.74) ** 2
            if abs(f) < 1 and e > 0:
                z, m, p = laid(f, a * 2.6, -1)
                h = 0.3 + 0.38 * z + 0.32 * sqrt(e) + 0.12 * sin(tw + 1.6 * a)
                if z > 0.05 and h > best:
                    best, me, ply = h, 1 + j % 13 + 13 * i, p
            g = 0.62 * sin(tw * 0.5 + 0.6)
            bu = hypot((a - 0.56 * (1 if g > 0 else -1)) / 0.24, (v - j - 0.5) / 0.55)
            if bu < 1:
                h = 0.55 + 0.42 * sqrt(1 - bu * bu)
                if h > best:
                    best, me, ply = h, 200 + j % 13 + 13 * i, sin(9 * f + 7 * a)
    for s in range(3):
        c = 2 * floor(x / 2 + 0.5) + 0.2 * (s - 1) + 0.09 * sin(6.2832 * (y / 8 * (1 + s % 2)) + 2 * s + i * 0)
        d = (x - c) / 0.085
        if abs(d) < 1:
            z, m, p = laid(d, y * 4, 1)
            if 0.34 * z > best:
                best, me, ply = 0.34 * z, 600 + s + 3 * (floor(x / 2 + 0.5) % 4), p
    return best, me, ply
k    = spiral()
r    = tile_random(k.id, seed=1201).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1202)
hair = scratches(count=700, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1203)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix("#a4674a", "#e0b496", (0.3 * r + 0.3 * fuzz + 0.18 * k.ply + 0.35 * k.height).clamp())
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#ecdcbb", hair * fluffy * 0.5)
material(relief=0.05, tile_size=0.3, base=surface(albedo=mix("#4b3d33", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on, opacity=on))
