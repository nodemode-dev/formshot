# Chain sinnet rope, 40 cm across: monkey braid, one rope looped through itself in long chains, big round open loops, red and white marked line
fluffy = 0.3       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
@pixel(units=4, out="height id ply mark")
def chains(x, y):
    best, me, ply, mk = 0, 0, 0, 0
    i = floor(x)
    a = x - i - 0.5
    for n in range(4):
        v = y * 1.5 + 0.5 * (i % 2)
        j = floor(v) + n - 2
        dy = v - j
        for s in (-1, 1):
            t = clamp(dy / 1.75, 0, 1)
            c = s * (0.06 + 0.3 * sin(3.14159 * t) ** 0.7 * (1 - 0.25 * t))
            d = (a - c) / (0.135 - 0.0 * t)
            if abs(d) < 1 and dy > -0.05 and dy < 1.72:
                z, m, p = laid(d, dy * 3.0 + j, s)
                h = 0.62 - 0.32 * t + 0.32 * z
                if h > best and z > 0.05:
                    best, me, ply, mk = h, 1 + j % 6 + 6 * i + 40 * (s > 0) + 100 * (m % 3), p, 1 if m % 3 == 0 else 0
        e = hypot(a / 0.24, (dy - 0.06) / 0.24)
        if e < 1 and dy < 0.12:
            h = 0.6 + 0.34 * sqrt(1 - e * e)
            if h > best:
                best, me, ply = h, 500 + j % 6 + 6 * i, sin(16 * a)
    return best, me, ply, mk
k    = chains()
r    = tile_random(k.id, seed=1231).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1232)
hair = scratches(count=400, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1233)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix(mix("#a39b8c", "#e8e2d4", (0.3 * r + 0.3 * fuzz + 0.18 * k.ply + 0.35 * k.height).clamp()), "#b53a35" * (0.7 + 0.5 * fuzz), k.mark)
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#ebe5d8", hair * fluffy * 0.5)
material(relief=0.055, tile_size=0.4, base=surface(albedo=mix("#363a40", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on, opacity=on))
