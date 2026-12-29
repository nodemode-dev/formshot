# Stepped Chinese lattice, 80 cm across: nested frames tied by short bars, the step by step pattern of old study windows
vary = 0.5  # how much one strip differs from the next
aged = 0.4  # darkened by age
@pixel(units=2, out="e id uv lift")
def lay(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    e, who, u, v, up = -9, 0, 0, 0, 0
    for k in range(3):
        W = 0.5 - 0.15 * k
        w = 0.022 + 0.014 * (k == 0)
        bx = box(a, b, W, W)
        c = w - abs(bx)
        if c > e:
            e, who, up = c, 1 + k, k == 0
            u, v = a + 0.5, bx * 18 + 0.5
            if abs(a) > abs(b):
                u, who = b + 0.5, who + 3
        if k < 2:
            z = 0.16 - 0.05 * k
            for g in range(2):
                p, q = a, b
                if g > 0.5:
                    p, q = b, a
                if abs(q) < W and abs(q) > W - 0.15 and 0.018 - abs(abs(p) - z) > e:
                    e, who, u, v, up = 0.018 - abs(abs(p) - z), 8 + g + 2 * k + 4 * (p > 0) + 8 * (q > 0), abs(q) * 3, (abs(p) - z) * 25 + 0.5, 0
    return e, who + 30 * (i + 2 * j), (u, v), up
l    = lay()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = l.id, l.uv
    dx, dy = texel, texel
    if l.id(x + dx, y) != me:
        dx = -dx
    if l.id(x, y + dy) != me:
        dy = -dy
    p, q = l.uv(x + dx, y), l.uv(x, y + dy)
    p, q = p - uv, q - uv
    p, q = p - round(p), q - round(q)
    L = 2 ** (round(-2.8854 * log(max(hypot(p[0] / dx, q[0] / dy), 0.02))) / 2)
    W = 2 ** (round(-2.8854 * log(max(hypot(p[1] / dx, q[1] / dy), 0.02))) / 2)
    a, b, sk = uv[0] * L, uv[1] * W, 6137 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 6137) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 6137))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 6137))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 6137) - 0.5) - near + 0.05 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.1 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 6137) + 0.26 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 6137) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 6137)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 6137) < 0:
            ca, cb = L * rnd(me, 13 + k, 6137), W * (0.1 + 0.8 * rnd(me, 16 + k, 6137)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 6137))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.438 * fine - 0.18 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.27 * fine - 0.5 * pore * 0.45 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(l.id, seed=1271).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=6269)
top  = l.e.smoothstep(0, 0.014)
wood = ramp(w.grain, [(0.0, "#2f1712"), (0.33, "#4f281c"), (0.67, "#6d3b28"), (1.0, "#875239")]) * (1 + vary * 0.6 * (r - 0.5)) * (0.82 + 0.36 * d.tone)
wood = mix(wood, wood * "#8a6a4c", (aged * (0.4 + fbm(freq=3, octaves=6, seed=3588))).clamp())
deep = (1 - top) * top.blur(0.012)
back = mix("#d9cfb8", "#ece4d0", fbm(freq=40, octaves=5, gain=0.8, seed=2390)) * (1 - 0.75 * deep)
material(relief=0.02, tile_size=0.8, base=surface(albedo=mix(back, wood, top), roughness=mix(0.9, 0.55 + 0.1 * (1 - w.grain), top), height=mix(0.12, 0.9 + 0.05 * l.lift + 0.03 * w.height, top)))
