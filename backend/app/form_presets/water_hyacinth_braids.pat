# Water hyacinth weave, 40 cm across: pairs of fat twisted water hyacinth cords laid like plaits and woven over and under each other, chunky storage basket in brown grey
hairy = 0.4        # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    return sqrt(max(1 - d * d, 0)) * (0.62 + 0.38 * sqrt(max(1 - (f / 0.52) ** 2, 0))), n, sin(6.2832 * (2.5 * f - 1.7 * lay * w))
@pixel(units=6, out="height id along")
def chunk(x, y):
    x, y = (x + 0.45) % 6, (y + 0.45) % 6
    i, j = floor(x), floor(y)
    up = (i + j) % 2
    best, me, al = 0, 0, 0
    for w in range(2):
        a, b, lane = (x - i - 0.5, y, i) if w > 0 else (y - j - 0.5, x, j)
        c = (b - floor(b) - 0.5)
        lift = 0.42 * cos(3.14159 * c) if up == w else -0.2
        for n in range(2):
            s = 1 - 2 * n
            d = (a + 0.21 * s) / 0.225
            if abs(d) < 1:
                z, m, p = laid(d, b * 3.0 + 0.5 * n, s)
                h = 0.22 + lift + 0.42 * z
                if z > 0.05 and h > best:
                    best, me, al = h, 1 + lane + 10 * n + 60 * w + 200 * (m % 18), p
    return best, me, al
k    = chunk()
r    = tile_random(k.id, seed=941).value
wr   = 0.5 + 0.5 * k.along
fuzz = fbm(freq=130, octaves=5, gain=0.95, seed=942)
hair = scratches(count=900, length=(0.02, 0.08), width=0.0009, angle_spread=180, curve=0.8, seed=943)
leaf = ramp((0.5 * r + 0.3 * wr + 0.35 * fuzz - 0.1).clamp(), [(0, "#6a4f35"), (0.35, "#997850"), (0.7, "#bfa078"), (1, "#d6c09a")]) * (0.3 + 0.75 * k.height.smoothstep(0.05, 0.9))
material(relief=0.045, tile_size=0.4, base=surface(albedo=mix(leaf, "#dcc8a2", hair * hairy * 0.5), roughness=0.82 + 0.1 * fuzz, height=0.93 * k.height + 0.03 * wr + 0.03 * fuzz + 0.02 * hair))
