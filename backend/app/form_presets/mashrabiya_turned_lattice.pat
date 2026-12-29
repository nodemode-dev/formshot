# Mashrabiya lattice, 50 cm across: turned beads and spindles slotted into each other in a diagonal grid, the balcony screens of Cairo
vary = 0.5  # how much one strip differs from the next
dust = 0.3  # dust in the corners
@pixel(units=1, out="e id uv lift")
def lay(x, y):
    p, q = (x + y) * 4, (x - y) * 4
    e, who, u, v, up = -9, 0, 0, 0, 0
    for g in range(2):
        a, b = p, q
        if g > 0.5:
            a, b = q, p
        j = round(b)
        c, t_ = b - j, a - round(a)
        w = 0.07 + 0.05 * (abs(abs(t_) - 0.32) < 0.035) + 0.075 * sqrt(max(1 - ((abs(t_) - 0.5) / 0.13) ** 2, 0))
        k = 1 - (c / w) ** 2
        if (w - abs(c)) > e:
            e, who, u, v, up = w - abs(c), 1 + g + 2 * (j % 8 + 8 * (round(a) % 8)), t_ + 0.5, c / w / 2 + 0.5, sqrt(max(k, 0)) * w * 9
    r = hypot(p - round(p), q - round(q))
    c = 0.23 - r
    if c > 0 and sqrt(max(1 - (r / 0.23) ** 2, 0)) * 2 > up:
        e, who, u, v, up = c, 300 + round(p) % 8 + 8 * (round(q) % 8), (p - round(p)) * 2 + 0.5, (q - round(q)) * 2 + 0.5, sqrt(max(1 - (r / 0.23) ** 2, 0)) * 2.1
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
    a, b, sk = uv[0] * L, uv[1] * W, 3478 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 3478) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 3478))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 3478))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 3478) - 0.5) - near + 0.05 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.1 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 3478) + 0.26 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 3478) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 3478)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 3478) < 0:
            ca, cb = L * rnd(me, 13 + k, 3478), W * (0.1 + 0.8 * rnd(me, 16 + k, 3478)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 3478))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.438 * fine - 0.18 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.27 * fine - 0.5 * pore * 0.45 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(l.id, seed=1036).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=4746)
top  = l.e.smoothstep(0, 0.014)
wood = ramp(w.grain, [(0.0, "#6e4a28"), (0.33, "#93683a"), (0.67, "#b0844f"), (1.0, "#c59f6b")]) * (1 + vary * 0.6 * (r - 0.5)) * (0.82 + 0.36 * d.tone)
deep = (1 - top) * top.blur(0.012)
back = "#231d19" * (1 - 0.75 * deep)
back = mix(back, "#a39a8c", (deep * dust * d.tint * 1.6).clamp())
material(relief=0.028, tile_size=0.5, base=surface(albedo=mix(back, wood, top), roughness=mix(0.9, 0.55 + 0.1 * (1 - w.grain), top), height=mix(0.1, 0.9 + 0.55 * l.lift + 0.03 * w.height, top)))
