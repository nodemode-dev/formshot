# Kikko kumiko screen, 50 cm across: tortoiseshell hexagons one inside the other joined by short spokes, dark lacquered backing
vary = 0.5  # how much one strip differs from the next
dust = 0.3  # dust in the corners
@helper
def hexcell(x, y, N, R):
    """nearest centre of a honeycomb, N across and R rows: way from it, column, row"""
    z = y * R / units
    X = x * N / units
    best, dx, dy, ci, cj = 9, 0, 0, 0, 0
    for m in range(2):
        j = 2 * round((z - m) / 2) + m
        i = round(X - 0.5 * m)
        px, py = X - i - 0.5 * m, (z - j) * 0.866
        if hypot(px, py) < best:
            best, dx, dy, ci, cj = hypot(px, py), px, py, i % N, j % R
    return dx, dy, ci, cj

@pixel(units=4, out="e id uv lift")
def lay(x, y):
    dx, dy, i, j = hexcell(x, y, 3, 4)
    a = atan2(dy, dx) / 1.0472 + 6.5
    s = floor(a)
    f = (a - s - 0.5) * 1.0472
    r = hypot(dx, dy)
    p, q = r * cos(f), r * sin(f)
    me = 1 + 24 * (i + 3 * j)
    e, who, u, v, up = 0.042 - (0.5 - p), me + s % 6, q + 0.5, (0.5 - p) * 12, 1
    for g in range(2):
        c = 0.02 - abs(p - 0.33 + 0.17 * g)
        if c > e:
            e, who, u, v, up = c, me + 6 + s % 6 + 6 * g, q + 0.5, (p - 0.33 + 0.17 * g) * 24 + 0.5, 0
    h_ = 0.02 - r * sin(0.5236 - abs(f))
    if r > 0.19 and h_ > e and r < 0.39:
        e, who, u, v, up = h_, me + 18 + round(a) % 6, r, h_ * 24, 0
    return e, who, (u, v), up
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
    a, b, sk = uv[0] * L, uv[1] * W, 3257 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 3257) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 3257))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 3257))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 3257) - 0.5) - near + 0.05 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.1 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 3257) + 0.26 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 3257) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 3257)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 3257) < 0:
            ca, cb = L * rnd(me, 13 + k, 3257), W * (0.1 + 0.8 * rnd(me, 16 + k, 3257)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 3257))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.438 * fine - 0.18 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.27 * fine - 0.5 * pore * 0.45 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(l.id, seed=8975).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=7437)
top  = l.e.smoothstep(0, 0.014)
wood = ramp(w.grain, [(0.0, "#8d5530"), (0.33, "#b1764a"), (0.67, "#c99565"), (1.0, "#dcb185")]) * (1 + vary * 0.6 * (r - 0.5)) * (0.82 + 0.36 * d.tone)
deep = (1 - top) * top.blur(0.012)
back = mix("#3a1512", "#5a211b", fbm(freq=6, octaves=5, seed=7934)) * (1 - 0.75 * deep)
back = mix(back, "#a39a8c", (deep * dust * d.tint * 1.6).clamp())
material(relief=0.018, tile_size=0.5, base=surface(albedo=mix(back, wood, top), roughness=mix(0.25, 0.55 + 0.1 * (1 - w.grain), top), height=mix(0.12, 0.9 + 0.05 * l.lift + 0.03 * w.height, top)))
