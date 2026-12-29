# Ladybirds, 5 cm across: a huddle of red and orange beetles for the winter, black spots, white cheeks
orange = 0.4       # share of orange ones
@pixel(units=6, out="height id part a l")
def bugs(x, y):
    best, me, pt, aa, ll = 0, 0, 0, 0, 0
    for g in range(25):
        i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
        u, v = i % 6, j % 6
        dx, dy = x - i - 0.5 * (j % 2) - 0.25 - 0.4 * (rnd(u, v, 1801) - 0.5), y - j - 0.5 - 0.4 * (rnd(u, v, 1802) - 0.5)
        th = 6.2832 * rnd(u, v, 1803)
        l, a = dx * cos(th) + dy * sin(th), dy * cos(th) - dx * sin(th)
        s = 0.92 + 0.14 * rnd(u, v, 1804)
        l, a = l / s, a / s
        lift = 0.25 * rnd(u, v, 1805)
        d = (l / 0.56) ** 2 + (a / 0.47) ** 2
        n = ((l - 0.42) / 0.2) ** 2 + (a / 0.33) ** 2
        z, p = 0, 0
        if d < 1:
            z, p = 0.55 * sqrt(1 - d) + 0.15 + lift, 1
        if n < 1 and d > 0.78:
            z, p = 0.3 * sqrt(1 - n) + 0.13 + lift, 2
        if z > best:
            best, me, pt, aa, ll = z, 1 + u + 6 * v, p, a, l
    return best, me, pt, aa, ll
b    = bugs()
r    = tile_random(b.id, seed=1811).value
q    = tile_random(b.id, seed=1812).value
@pixel(units=1, out="spot seam cheek")
def paint(x, y, a=b.a, l=b.l, q=q):
    m = 0
    for k in range(4):
        cx, cy, r = 0.26 - 0.25 * k, 0.27 - 0.09 * abs(k - 1) + 0.03 * k, 0.085 + 0.03 * (k == 1)
        m = max(m, smoothstep(hypot(l - cx, abs(a) - cy), r, r - 0.02) * (k < 1.5 + 4 * q))
    m = max(m, smoothstep(hypot(l - 0.36, a), 0.085, 0.065))
    return m, smoothstep(abs(a), 0.014, 0.004), smoothstep(hypot((l - 0.44) * 0.8, abs(a) - 0.22), 0.1, 0.07)
p    = paint()
fine = fbm(freq=80, octaves=4, gain=0.8, seed=1813)
shell = mix(mix("#a81a14", "#d63622", q), mix("#d9701c", "#eda03a", q), (r - 1 + orange).smoothstep(0, 0.02))
wing = mix(mix(shell, "#241f20", p.spot), "#3a1412", p.seam * 0.8)
head = mix("#262324", "#ede9dc", p.cheek)
bark = mix("#4b3d30", "#7d6a55", fbm(freq=14, octaves=6, gain=0.65, seed=1814))
col  = mix(bark, mix(wing, head, (b.part - 1).clamp()), b.part.clamp())
material(relief=0.13, tile_size=0.05, base=surface(albedo=col, roughness=0.8 - 0.66 * b.part.clamp() + 0.06 * fine, height=b.height - 0.05 * p.seam * b.part.clamp() + 0.08 * fine * (1 - b.part.clamp())))
