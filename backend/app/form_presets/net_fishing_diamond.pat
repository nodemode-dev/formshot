# Fishing net, 50 cm across: thin green twine in long diamond meshes, a small sheet bend knot at every crossing, over dark water blue
fluffy = 0.4       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
@pixel(units=6, out="height id ply")
def net(x, y):
    best, me, ply = 0, 0, 0
    v = y * 1.0
    for n in range(2):
        for m in range(2):
            j = floor(v) + m
            i = floor(x - 0.5 * (j % 2) + 0.5) + 0 * n
            kx, ky = i + 0.5 * (j % 2), j
            dx, dy = x - kx, v - ky
            g = 0.13 * (rnd(i % 6, j % 6, 1161) - 0.5)
            for s in (-1, 1):
                if n < 1:
                    e, t = line(x, v, kx, ky, kx + 0.5 * s, ky + 1)
                    e = abs(e + 0.05 * s * sin(3.14159 * t) * (rnd((i + s) % 6, j % 6, 1162) - 0.5))
                    if e < 0.045:
                        z, b, p = laid(e / 0.045 * (1 if dx > 0 else -1), t * 16, 1)
                        if 0.5 * z > best:
                            best, me, ply = 0.5 * z, 1 + i % 6 + 6 * (j % 6) + 40 * (s > 0), p
                    e, t = line(x, v, kx, ky, kx + 0.5 * s, ky - 1)
                    if e < 0.045:
                        z, b, p = laid(e / 0.045 * (1 if dx > 0 else -1), t * 16, 1)
                        if 0.5 * z > best:
                            best, me, ply = 0.5 * z, 1 + i % 6 + 6 * (j % 6) + 40 * (s > 0), p
            q = hypot(dx / 0.13, dy / 0.15)
            if q < 1:
                w = sin(2.6 * atan2(dy + 0.02, dx) + 17 * q + 1)
                z = 0.45 + 0.42 * sqrt(1 - q * q) + 0.12 * w
                if z > best:
                    best, me, ply = z, 200 + i % 6 + 6 * (j % 6), w
    return best, me, ply
k    = net()
r    = tile_random(k.id, seed=1163).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1164)
hair = scratches(count=250, length=(0.005, 0.02), width=0.0009, angle_spread=180, curve=0.9, seed=1165)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix("#1f5a50", "#6fae98", (0.35 * r + 0.3 * fuzz + 0.18 * k.ply + 0.3 * k.height).clamp())
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#6fae98", hair * fluffy * 0.5)
material(relief=0.02, tile_size=0.5, base=surface(albedo=mix("#1f3346", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on))
