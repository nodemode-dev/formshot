# Macrame diamond panel, 40 cm across: raised lines of clove hitches crossing into diamonds, cords fanned smoothly inside, a round knot in each middle, natural cotton wall hanging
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
def panel(x, y):
    best, me, ply = 0, 0, 0
    u, v = floor(x), floor(y)
    a, b = x - u - 0.5, y - v - 0.5
    e = abs(a) + abs(b)
    s = 1 if a * b > 0 else -1
    if e > 0.5:
        a, b = a - (0.5 if a > 0 else -0.5), b - (0.5 if b > 0 else -0.5)
    e = abs(a) + abs(b)
    s = 1 if a * b > 0 else -1
    c = (x - round(x * 2) / 2) * 0 + x
    w = a * (1 + 0.55 * (1 - 2 * abs(b)) * (0.5 - abs(a)))
    n = floor(w * 22)
    d = (w * 22 - n - 0.5) / 0.53
    z, m, p = laid(d, b * 26, 1)
    best, me, ply = 0.12 + 0.3 * z + 0.12 * (0.5 - e), 1 + n + 30 + 70 * ((floor(x + 0.5) + floor(y + 0.5)) % 2), p
    for row in range(2):
        t = (0.5 - e - 0.028 - 0.056 * row) / 1.4142 / 0.0215
        if abs(t) < 1:
            q = (a - s * b) * 14 + 0.35 * t
            j = floor(q)
            f = (q - j - 0.5) / 0.52
            h = 0.5 + 0.28 * sqrt(1 - t * t) + 0.2 * sqrt(max(1 - f * f, 0)) * sqrt(1 - t * t)
            if h > best:
                best, me, ply = h, 400 + j + 40 + 100 * row + 200 * (s > 0), sin(9 * t + 3 * f)
    r = hypot(a, b) / 0.115
    if r < 1:
        k = floor((a * 0.7 + b * 0.7) / 0.05 + 0.5) 
        f = ((a * 0.7 + b * 0.7) / 0.05 + 0.5 - k - 0.5) / 0.52
        h = 0.5 + 0.42 * sqrt(1 - r * r) + 0.12 * sqrt(max(1 - f * f, 0))
        best, me, ply = h, 900 + k, sin(60 * (a - b) + 3 * f)
    return best, me, ply
k    = panel()
r    = tile_random(k.id, seed=1211).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1212)
hair = scratches(count=1000, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1213)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix("#b5a486", "#ece2cc", (0.35 * r + 0.3 * fuzz + 0.18 * k.ply + 0.3 * k.height).clamp())
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#ece2cc", hair * fluffy * 0.5)
material(relief=0.03, tile_size=0.4, base=surface(albedo=mix("#2a2622", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on))
