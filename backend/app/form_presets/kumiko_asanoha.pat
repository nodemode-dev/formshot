# Asanoha kumiko screen, 40 cm across: hemp leaf pattern of slim cypress strips fitted without nails over dark cloth
vary = 0.5  # how much one strip differs from the next
dust = 0.3  # dust in the corners
@helper
def tri(x, y, N, R):
    """the triangle of a three-way grid that x, y lies in: its corners and a number"""
    h = N / R
    z = y / h
    j = floor(z)
    u = x - z / 2
    i = floor(u)
    fz, fu = z - j, u - i
    k = 0
    ax, ay, bx, by, cx, cy = i + j / 2, j * h, i + 1 + j / 2, j * h, i + 0.5 + j / 2, j * h + h
    if fu + fz > 1:
        k = 1
        ax, ay, bx, by, cx, cy = i + 1.5 + j / 2, j * h + h, i + 0.5 + j / 2, j * h + h, i + 1 + j / 2, j * h
    return ax, ay, bx, by, cx, cy, k + 2 * (floor(i + j / 2 + 0.25) % N + N * (j % R))


@pixel(units=5, out="e id uv lift")
def lay(x, y):
    ax, ay, bx, by, cx, cy, me = tri(x, y, 5, 6)
    mx, my = (ax + bx + cx) / 3, (ay + by + cy) / 3
    e, who, a, b, up = -1, 0, 0, 0, 0
    for k in range(3):
        d, s = line(x, y, ax, ay, bx, by)
        if 0.05 - d > e:
            e, who, a, b, up = 0.05 - d, 1 + me * 0 + k + 3 * (round((ax + bx) * 2) % 20 + 20 * (round((ay + by) * 6 / 5) % 12)), s, d / 0.05 / 2 + 0.5, 1
        d, s = line(x, y, ax, ay, mx, my)
        if 0.026 - d > e:
            e, who, a, b, up = 0.026 - d, 2000 + 3 * me + k, s * 0.6, d * 19 + 0.5, 0
        ax, ay, bx, by, cx, cy = bx, by, cx, cy, ax, ay
    return e, who, (a, b), up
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
    a, b, sk = uv[0] * L, uv[1] * W, 2337 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 2337) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 2337))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 2337))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 2337) - 0.5) - near + 0.05 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.1 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 2337) + 0.26 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 2337) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 2337)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 2337) < 0:
            ca, cb = L * rnd(me, 13 + k, 2337), W * (0.1 + 0.8 * rnd(me, 16 + k, 2337)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 2337))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.438 * fine - 0.18 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.27 * fine - 0.5 * pore * 0.45 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(l.id, seed=3071).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=1813)
top  = l.e.smoothstep(0, 0.014)
wood = ramp(w.grain, [(0.0, "#b98d56"), (0.33, "#d1ab76"), (0.67, "#e0c294"), (1.0, "#ebd6b1")]) * (1 + vary * 0.6 * (r - 0.5)) * (0.82 + 0.36 * d.tone)
deep = (1 - top) * top.blur(0.012)
back = "#2b2723" * (1 - 0.75 * deep)
back = mix(back, "#a39a8c", (deep * dust * d.tint * 1.6).clamp())
material(relief=0.02, tile_size=0.4, base=surface(albedo=mix(back, wood, top), roughness=mix(0.9, 0.55 + 0.1 * (1 - w.grain), top), height=mix(0.12, 0.9 + 0.05 * l.lift + 0.03 * w.height, top)))
