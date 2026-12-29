# Aran cable knit, 40 cm across: thick cream ropes that cross over each other between columns of purl
plump = 0.7        # thickness of the ropes
@pixel(units=4, out="height id along rope")
def cable(x, y):
    i = floor(x)
    a = (x - i - 0.5) * 2
    best, me, al, rp = 0, 0, 0, 0
    t = y * 6.2832 / 2 + 3.1416 * (i % 2)
    for k in range(2):
        ph = t + 3.1416 * k
        cx = 0.27 * sin(ph)
        z = 0.5 + 0.5 * cos(ph)
        d = (a - cx) / 0.27
        if abs(d) < 1:
            h = 0.45 + 0.3 * z + 0.28 * sqrt(1 - d * d)
            if h > best:
                best, me, al, rp = h, 1 + k + 2 * i, d, 1
    if best == 0:
        v = y * 9
        j = floor(v)
        u = a * 5 + (j % 2) * 0.5
        q = hypot(u - floor(u) - 0.5, (v - j - 0.5) * 0.9)
        best, me = 0.22 + 0.16 * sqrt(max(1 - (q / 0.55) ** 2, 0)), 50 + i
        al = 0
    return best, me, al, rp
c    = cable()
@pixel(units=4, out="loop")
def loops(x, y):
    i = floor(x)
    a = (x - i - 0.5) * 2
    t = y * 6.2832 / 2 + 3.1416 * (i % 2)
    s = c.along(x, y)
    u = s * 2
    k = floor(u)
    f = abs(u - k - 0.5)
    v = y * 11 - 1.1 * abs(f - 0.0) * 1.6
    g = v - floor(v) - 0.5
    return sqrt(max(1 - (g / 0.55) ** 2, 0)) * sqrt(max(1 - ((f - 0.25) / 0.3) ** 2, 0))
l    = loops() * c.rope
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=3)
twist = aniso_noise(scale=(90, 200), octaves=3, gain=0.8, seed=4)
hair = scratches(count=500, length=(0.02, 0.07), width=0.0009, angle_spread=180, curve=1.0, seed=5)
wool = mix("#a5967a", "#f0e7d2", (0.35 * l + 0.4 * c.height + 0.2 * twist + 0.15 * fuzz).clamp())
material(relief=0.05, tile_size=0.4, base=surface(albedo=wool, roughness=0.93, height=plump * c.height + 0.13 * l + 0.03 * fuzz + 0.015 * hair))
