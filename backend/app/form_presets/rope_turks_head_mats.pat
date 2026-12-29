# Turk's head rope mats, 60 cm across: round knotted mats of doubled cotton rope, rosettes with interlaced petals like a sailor's trivet, on slate
fluffy = 0.4       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
@pixel(units=2, out="height id ply")
def turk(x, y):
    p, q = x % 1 - 0.5, y % 1 - 0.5
    r, a = hypot(p, q), atan2(q, p)
    who = floor(x) + 2 * floor(y)
    best, me, ply = 0, 0, 0
    for n in range(3):
        for s in range(3):
            t = (a + 6.2832 * n) * 2.6667 + who
            c = 0.3 + (0.115 + 0.0) * sin(t)
            sl = 0.115 * 2.6667 * cos(t) / max(r, 0.05)
            d = ((r - c) / sqrt(1 + sl * sl) - 0.036 * (s - 1)) / 0.0175
            if abs(d) < 1:
                z, m, b = laid(d, (a + 6.2832 * n) * 15, 1)
                h = 0.4 + 0.33 * sin(t * 2 + 1.5708 + 1.5708) * (1 if cos(t) > 0 else -1) + 0.36 * z
                if z > 0.08 and h > best:
                    best, me, ply = h, 1 + 60 * who + 10 * n + s, b
    return best, me, ply
k    = turk()
r    = tile_random(k.id, seed=1191).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1192)
hair = scratches(count=600, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1193)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix("#a8977a", "#efe5cf", (0.35 * r + 0.3 * fuzz + 0.18 * k.ply + 0.3 * k.height).clamp())
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#efe5cf", hair * fluffy * 0.5)
material(relief=0.036, tile_size=0.6, base=surface(albedo=mix("#3b4046", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on))
