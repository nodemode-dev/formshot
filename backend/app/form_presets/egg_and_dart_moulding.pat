# Egg and dart moulding, 60 cm across: classical carved bands, eggs between darts, beads and reels, overlapping leaves
age  = 0.6  # dark wax and dirt in the hollows
wear = 0.35  # where feet have worn it pale
@pixel(units=8, out="height id uv joint")
def lay(x, y):
    x, y = (x + 0.3) % 8, (y + 0.2) % 8
    z = y % 8
    h, g = 0.5, 0
    if z < 2.6:
        s = x / 1.3333
        u = (s - floor(s) - 0.5) * 1.3333
        v = z - 1.15
        egg = hypot(u / 0.37, v / (0.9 - 0.18 * (v > 0) * 0 + 0.12 * (v < 0)))
        h = 0.32 + 0.12 * sin(z / 2.6 * 3.14159)
        h = max(h, 0.62 * smoothstep(abs(egg - 1.33), 0.2, 0.05))
        if egg < 1:
            h = 0.35 + 0.65 * sqrt(1 - egg * egg)
        w = abs(abs(u) - 0.66667)
        dart = 0.1 * (1 - smoothstep(z, 1.4, 2.4)) + 0.02
        if w < dart * 1.6 and z > 0.1:
            h = max(h, 0.75 - 2.2 * w)
        g = smoothstep(abs(egg - 1), 0.08, 0.0)
    elif z < 3:
        h = 0.85
    elif z < 4:
        s = x / 2
        u = (s - floor(s)) * 2
        v = z - 3.5
        h = 0.2
        if u < 1.2:
            h = 0.2 + 0.75 * sqrt(max(1 - ((u - 0.6) / 0.56) ** 2 - (v / 0.42) ** 2, 0))
        else:
            for k in range(2):
                h = max(h, 0.2 + 0.6 * sqrt(max(1 - ((u - 1.4 - 0.38 * k) / 0.12) ** 2 - (v / 0.4) ** 2, 0)))
    elif z < 4.35:
        h = 0.8
    elif z < 7.2:
        v = (z - 4.35) / 2.85
        for m in range(2):
            s = x - 0.5 * m
            u = abs(s - round(s))
            lim = 0.5 * sqrt(max(1 - ((v - 0.15 * m) / (0.98 - 0.12 * m)) ** 2, 0)) * 0.96
            if u < lim and (m < 0.5 or h < 0.52):
                h = 0.45 + 0.35 * v - 0.14 * m + 0.16 * smoothstep(lim - u, 0.0, 0.1) - 0.12 * smoothstep(u, 0.07, 0.0) - 0.05 * abs(sin((u * 1.5 + v) * 16)) * smoothstep(u, 0.05, 0.15)
        g = 0
    else:
        h = 0.95 - 0.25 * smoothstep(abs(z - 7.6), 0.1, 0.02)
    return h, 1 + floor(z > 2.8), (x / 8, y / 8), 0.5 * g + smoothstep(min(abs(z - 2.6), min(abs(z - 3), min(abs(z - 4), min(abs(z - 4.35), abs(z - 7.2))))), 0.04, 0.01) * 0.7
t    = lay()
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
    a, b, sk = uv[0] * L, uv[1] * W, 6584 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 6584) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 6584))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 6584))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 6584) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 6584) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 6584) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 9 * (0.75 + 0.5 * rnd(me, 7, 6584)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 6584) < 0:
            ca, cb = L * rnd(me, 13 + k, 6584), W * (0.1 + 0.8 * rnd(me, 16 + k, 6584)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 6584))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.325 * fine - 0.12 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.18 * fine - 0.5 * pore * 0.3 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=6658).value, tile_random(t.id, seed=4116).value
soft = fbm(freq=3, octaves=6, gain=0.62, seed=1669)
line = w.grain
body = ramp(line, [(0.0, "#b58f45"), (0.33, "#cba85e"), (0.67, "#dabd7b"), (1.0, "#e6cf98")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=8947)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
rub  = curvature(t.height, radius=0.01).convex * wear
body = mix(body, body * 0.7 + 0.2, rub.clamp() * 0.7)
material(relief=0.05, tile_size=0.6, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.3 + 0.1 * (1 - line), height=t.height + 0.03 * w.height))
