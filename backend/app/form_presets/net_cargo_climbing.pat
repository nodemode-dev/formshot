# Climbing net, 90 cm across: thick square rope net with heavy wrapped knots at the crossings, playground scramble net and cargo net over dark planks
fluffy = 0.4       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
@pixel(units=3, out="height id ply")
def net(x, y):
    best, me, ply = 0, 0, 0
    i, j = floor(x), floor(y)
    dx, dy = x - i - 0.5, y - j - 0.5
    sx, sy = 0.05 * sin(6.2832 * (y - 0.5)) * (1 - 2 * (i % 2)), 0.05 * sin(6.2832 * (x - 0.5)) * (1 - 2 * (j % 2)) 
    d = (dx - 0.06 * sin(6.2832 * dy)) / 0.095
    if abs(d) < 1:
        z, n, p = laid(d, y * 7, 1)
        best, me, ply = 0.55 * z, 1 + i + 3 * (n % 3), p
    d = (dy - 0.06 * sin(6.2832 * dx)) / 0.095
    if abs(d) < 1:
        z, n, p = laid(d, x * 7, 1)
        if 0.62 * z > best:
            best, me, ply = 0.62 * z, 20 + j + 3 * (n % 3), p
    for s in range(3):
        a = 0.7854 if s < 2 else -0.7854
        u, v = dx * cos(a) + dy * sin(a), dy * cos(a) - dx * sin(a)
        v = v - (0.105 * (2 * s - 1) if s < 2 else 0)
        e = v / 0.095
        q = 1 - (u / 0.24) ** 2
        if abs(e) < 1 and q > 0:
            z, n, p = laid(e, u * 7, 1)
            h = 0.42 * z + 0.52 * sqrt(q) + (0.1 if s > 1 else 0)
            if h > best and z > 0.1:
                best, me, ply = h, 60 + i + 3 * j + 10 * s + 50 * (n % 3), p
    return best, me, ply
k    = net()
r    = tile_random(k.id, seed=1171).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1172)
hair = scratches(count=700, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1173)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix("#7d6a4c", "#dccaa0", (0.35 * r + 0.3 * fuzz + 0.18 * k.ply + 0.3 * k.height).clamp())
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#dccaa0", hair * fluffy * 0.5)
material(relief=0.07, tile_size=0.9, base=surface(albedo=mix("#2c2722", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on, opacity=on))
