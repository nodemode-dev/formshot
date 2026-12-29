# Ocean plait rope mat, 60 cm across: thump mat of three parallel ropes curving over and under in an endless interlace, natural manila doormat and stair tread
fluffy = 0.4       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
@pixel(units=4, out="height id ply")
def mat(x, y):
    best, me, ply = 0, 0, 0
    for w in range(2):
        a, b = (x, y) if w > 0 else (y, x)
        for m in range(3):
            i = floor(a) + m - 1
            s = 1 - 2 * (i % 2)
            c = i + 0.5 + 0.3 * s * sin(3.14159 * b)
            sl = 0.3 * 3.14159 * cos(3.14159 * b)
            v = (a - c) / sqrt(1 + 0.75 * sl * sl)
            for n in range(3):
                d = (v - 0.23 * (n - 1)) / 0.117
                if abs(d) < 1:
                    z, q, p = laid(d, b * 4.5 + 0.3 * n, 1)
                    j = floor(b)
                    up = 0.5 + 0.5 * cos(3.14159 * (b - 0.5 + i + w))
                    h = 0.18 + 0.48 * smoothstep(up, 0.12, 0.8) + 0.32 * z
                    if z > 0.05 and h > best:
                        best, me, ply = h, 1 + 200 * w + 12 * (i % 4) + 3 * n + q % 3, p
    return best, me, ply
k    = mat()
r    = tile_random(k.id, seed=1241).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1242)
hair = scratches(count=1200, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1243)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix("#7f6238", "#d9b97c", (0.35 * r + 0.3 * fuzz + 0.18 * k.ply + 0.3 * k.height).clamp())
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#d9b97c", hair * fluffy * 0.5)
material(relief=0.045, tile_size=0.6, base=surface(albedo=mix("#2a2622", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on))
