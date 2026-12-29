# Shipping crate, 1 m across: rough pine slats nailed in a frame, black stencilled arrows and bars, scuffed on many quays
scuffs= 0.4  # scuffs and dirt
ink   = 0.75  # how black the stencil still is
@pixel(units=6, out="height id uv nail joint ink")
def crate(x, y):
    x, y = (x + 0.3) % 6, (y + 0.3) % 6
    a, b = min(x, 6 - x), min(y, 6 - y)
    e, n, h, me, u, v, k = 0, 9, 0, 0, 0, 0, 0
    if a < 0.62:
        e, h, me, u, v = min(a, 0.62 - a), 0.95, 1 + (x > 3), y / 6, a / 0.62
        for m in range(6):
            n = min(n, hypot(a - 0.2 - 0.22 * (m % 2), y - m - 0.5))
    elif b < 0.62:
        e, h, me, u, v = min(min(b, 0.62 - b), a - 0.62), 0.9, 3 + (y > 3), x / 6, b / 0.62
        n = hypot(abs(x - round(x - 0.5) - 0.5) - 0.0, b - 0.31)
    else:
        z = (y - 0.62) / 0.952
        j = floor(z)
        f = z - j
        e, h, me, u, v = min(min(f, 1 - f) * 0.952, a - 0.62), 0.5 + 0.06 * rnd(j, 1, 23), 10 + j, x / 6, f
        for m in range(2):
            c = abs(x - 2.1 - 1.8 * m)
            up = 0
            if y > 1.5 and y < 2.4:
                up = c < (y - 1.5) * 0.62
            if y >= 2.4 and y < 3.7:
                up = c < 0.24
            k = max(k, up)
        if y > 4 and y < 4.22 and x > 1.4 and x < 4.6:
            k = 1
    e += 0.012 * fbm(x, y, 0.4, 0.2, 24, 4)
    return h * smoothstep(e, 0.0, 0.05), me, (u, v), smoothstep(n, 0.045, 0.03), smoothstep(e, 0.04, 0.012), k
t    = crate()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    dx, dy = texel, texel
    if t.id(x + dx, y) != me:
        dx = -dx
    if t.id(x, y + dy) != me:
        dy = -dy
    p, q = t.uv(x + dx, y), t.uv(x, y + dy)
    p, q = p - uv, q - uv
    p, q = p - round(p), q - round(q)
    L = 2 ** (round(-2.8854 * log(max(hypot(p[0] / dx, q[0] / dy), 0.02))) / 2)
    W = 2 ** (round(-2.8854 * log(max(hypot(p[1] / dx, q[1] / dy), 0.02))) / 2)
    a, b, sk = uv[0] * L, uv[1] * W, 5113 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 5113) < 0.5:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 5113))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 5113))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 5113) - 0.5) - near + 0.1 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.2 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 5113) + 0.52 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 5113) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 4 * (0.75 + 0.5 * rnd(me, 7, 5113)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 5113) < 0.25:
            ca, cb = L * rnd(me, 13 + k, 5113), W * (0.1 + 0.8 * rnd(me, 16 + k, 5113)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 5113))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.7 * fine - 0.32 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.48 * fine - 0.5 * pore * 0.8 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(t.id, seed=5606).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.25, seed=8492)
soft = fbm(freq=5, octaves=8, gain=0.65, seed=4498)
rub  = scratches(count=int(260 * scuffs + 1), length=(0.03, 0.2), width=0.002, angle_spread=70, breakup=0.4, seed=4951)
wood = ramp(w.grain, [(0, "#a0713f"), (0.5, "#cc9f66"), (1, "#e2c190")]) * (0.76 + 0.32 * r) * (0.75 + 0.5 * d.tone)
wood = mix(wood, "#6e5c48", soft.smoothstep(0.45, 0.7) * scuffs)
hold = (0.6 * w.grain + 0.7 * soft + 0.2 - 0.25 * rub).smoothstep(0.35, 0.55)
wood = mix(wood, "#24211f", t.ink * hold * ink)
wood = mix(mix(wood, "#5a3520", w.knots * 0.6), "#d8c09a", rub * 0.35)
wood = mix(mix(wood, "#231912", (t.joint * 0.85 + 0.7 * w.checks).clamp()), "#6b5548", t.nail)
material(relief=0.025, tile_size=1, base=surface(albedo=wood, roughness=0.82, height=t.height + 0.07 * w.height - 0.05 * t.nail - 0.03 * rub))
