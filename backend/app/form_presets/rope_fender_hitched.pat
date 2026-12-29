# Hitched rope fender, 30 cm across: half hitches worked round and round a boat fender, slanting ridges of tight tarred cord, knobbly hand-made cover
fluffy = 0.4       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
@pixel(units=9, out="height id ply")
def hitch(x, y):
    best, me, ply = 0, 0, 0
    for m in range(3):
        j = floor(y) + m - 1
        o = 0.3333 * (j % 9)
        i = floor(x - o)
        for n in range(2):
            c = i + o + 0.5 + n - (1 if x - o - i < 0.5 else 0)
            dx, dy = x - c, y - j - 0.5
            u, v = dx * 0.86 + dy * 0.5, dy * 0.86 - dx * 0.5
            e = (u - 0.42 * v * v) / 0.3
            q = 1 - (v / 0.82) ** 2
            if abs(e) < 1 and q > 0:
                z, a, p = laid(e, v * 3.2 + 0.5 * (floor(c) % 9), 1)
                h = 0.28 + 0.36 * z + 0.36 * sqrt(q) - 0.18 * v
                if h > best:
                    best, me, ply = h, 1 + floor(c) % 9 + 9 * (j % 9), p
            d = (dy - 0.42 + 0.1 * cos(6.2832 * dx)) / 0.2
            if abs(d) < 1:
                z, a, p = laid(d, x * 2, 1)
                if 0.5 * z > best:
                    best, me, ply = 0.5 * z, 200 + j % 9, p
    return best, me, ply
k    = hitch()
r    = tile_random(k.id, seed=1181).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1182)
hair = scratches(count=900, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1183)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix("#4a3a2a", "#a98a5c", (0.35 * r + 0.3 * fuzz + 0.18 * k.ply + 0.3 * k.height).clamp())
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#a98a5c", hair * fluffy * 0.5)
material(relief=0.04, tile_size=0.3, base=surface(albedo=mix("#2a2622", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on))
