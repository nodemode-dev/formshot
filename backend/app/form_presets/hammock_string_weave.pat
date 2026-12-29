# Hammock net, 50 cm across: cotton cords drawn into long narrow eyes, linked by twists, bands of turquoise, coral, yellow and white, mexican hammock
fluffy = 0.4       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
tone = ["#2f9aa0", "#e9e1cf", "#e46f51", "#e9b63f", "#e9e1cf", "#2f9aa0", "#c94f7a", "#e9e1cf"]
@pixel(units=16, out="height id ply color")
def strings(x, y):
    best, me, ply, col = 0, 0, 0, "#2c2a28"
    for n in range(3):
        i = floor(x) + n - 1
        s = 1 - 2 * (i % 2)
        t = y / 4 + 0.5
        w = cos(6.2832 * t)
        c = i + 0.5 + s * 0.41 * (1 if w > 0 else -1) * abs(w) ** 0.55
        for m in range(2):
            d = (x - c - 0.19 * (m - 0.5) * 1.0 * (0.4 + 0.6 * abs(w))) / 0.125
            if abs(d) < 1:
                z, q, p = laid(d, y * 3 + 0.5 * m, 1)
                h = 0.3 + 0.4 * z + 0.2 * (0.5 + 0.5 * sin(6.2832 * 2 * y / 4 + 3.14159 * m + 3.14159 * (i % 2)))
                if z > 0.05 and h > best:
                    best, me, ply, col = h, 1 + (i % 16) * 2 + m, p, tone[floor((i % 16) / 2)]
        kn = abs((y / 2 + 0.5) % 1 - 0.5) 
    for n in range(2):
        j = floor(y / 2 + 0.5)
        i = floor(x) + n
        if (i + j) % 2 < 1:
            e = hypot((x - i) / 0.3, (y - 2 * j) / 0.42)
            if e < 1 and 0.6 + 0.38 * sqrt(1 - e * e) > best:
                g = sin(7 * (y - 2 * j) + 6 * (x - i))
                best, me, ply, col = 0.6 + 0.3 * sqrt(1 - e * e) + 0.08 * g, 300 + i % 16 + 16 * (j % 8), g, tone[floor(((i - 1) % 16) / 2)]
    return best, me, ply, col
k    = strings()
r    = tile_random(k.id, seed=1251).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1252)
hair = scratches(count=500, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1253)
on   = k.height.smoothstep(0.03, 0.14)
tone = k.color * (0.6 + 0.35 * fuzz + 0.15 * r + 0.1 * k.ply)
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#e9dfc9", hair * fluffy * 0.5)
material(relief=0.022, tile_size=0.5, base=surface(albedo=mix("#2f3a34", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on, opacity=on))
