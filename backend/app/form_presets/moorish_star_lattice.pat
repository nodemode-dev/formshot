# Moorish star lattice, 60 cm across: eight-pointed stars and kites sawn out of thick walnut, straps running over and under
vary = 0.5  # how much one strip differs from the next
dust = 0.3  # dust in the corners
@pixel(units=3, out="e id uv lift")
def lay(x, y):
    x, y = (x + 0.13) % 3, (y + 0.13) % 3
    e, who, u, v, up = -9, 0, 0, 0, 0
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    for g in range(2):
        for k in range(2):
            p, q = a, b
            if g > 0.5:
                p, q = (a + b) * 0.70711, (a - b) * 0.70711
            if k > 0.5:
                p, q = q, p
            t_ = 0.27
            c = 0.034 - abs(abs(p) - t_)
            lim = 0.5
            if g > 0.5:
                lim = 0.44
            if c > 0 and abs(q) < lim:
                z = 0.5 + 0.5 * cos(q * 20 + 3.14 * k + 1.57 * g + 3.14 * (p > 0))
                if e < 0 or z > up:
                    e, who, u, v, up = c, 1 + g + 2 * k + 4 * (p > 0), q + 0.5, (abs(p) - t_) * 14 + 0.5, z
            elif e < 0:
                e = max(e, c)
    c = 0.05 - min(0.5 - abs(a), 0.5 - abs(b))
    if c > e:
        e, who, u, v, up = c, 9 + (abs(a) > abs(b)), (a + b) % 1, c * 10, 1
    return e, who + 12 * (floor(x) + 3 * floor(y)), (u, v), up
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
    a, b, sk = uv[0] * L, uv[1] * W, 4545 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4545) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4545))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4545))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4545) - 0.5) - near + 0.05 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.1 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4545) + 0.26 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4545) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 4545)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4545) < 0:
            ca, cb = L * rnd(me, 13 + k, 4545), W * (0.1 + 0.8 * rnd(me, 16 + k, 4545)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4545))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.438 * fine - 0.18 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.27 * fine - 0.5 * pore * 0.45 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(l.id, seed=167).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=4197)
top  = l.e.smoothstep(0, 0.014)
wood = ramp(w.grain, [(0.0, "#5a402c"), (0.33, "#7b5a40"), (0.67, "#977353"), (1.0, "#b18e6b")]) * (1 + vary * 0.6 * (r - 0.5)) * (0.82 + 0.36 * d.tone)
deep = (1 - top) * top.blur(0.012)
back = "#262a30" * (1 - 0.75 * deep)
back = mix(back, "#a39a8c", (deep * dust * d.tint * 1.6).clamp())
material(relief=0.03, tile_size=0.6, base=surface(albedo=mix(back, wood, top), roughness=mix(0.9, 0.55 + 0.1 * (1 - w.grain), top), height=mix(0.12, 0.9 + 0.05 * l.lift + 0.03 * w.height, top)))
