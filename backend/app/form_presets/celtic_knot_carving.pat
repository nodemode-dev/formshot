# Knotwork carving, 50 cm across: endless rounded bands looping over and under on a stippled ground, like an old church door
age  = 0.6  # dark wax and dirt in the hollows
wear = 0.5  # where feet have worn it pale
@helper
def strand(d, w):
    return sqrt(max(1 - (d / w) ** 2, 0)) - 0.16 * smoothstep(abs(d), 0.04, 0.015)

@pixel(units=2, out="height id uv joint")
def lay(x, y):
    p, q = (x + y) * 4, (x - y) * 4
    i, j = floor(p), floor(q)
    u, v = p - i - 0.5, q - j - 0.5
    w = 0.25
    m, n = i % 4, j % 4
    kind = 0
    if (m == 1 and n == 2) or (m == 3 and n == 0):
        kind = 1
    if (m == 2 and n == 1) or (m == 0 and n == 3):
        kind = 2
    h, d, a = 0, 9, 0
    if kind == 0:
        up = (i + j) % 2
        A, B = u, v
        if up > 0.5:
            A, B = v, u
        if abs(A) < w:
            h, d, a = 0.62 + 0.38 * strand(A, w), abs(A), B
        elif abs(B) < w:
            h, d, a = 0.3 + 0.7 * strand(B, w) * smoothstep(abs(A), w - 0.02, 0.5) + 0.0, abs(B), A
            h = max(h, 0.3)
    else:
        if kind == 2:
            u = -u
        k = sign(u + v)
        r = hypot(u - 0.5 * k, v - 0.5 * k) - 0.5
        if abs(r) < w:
            h, d, a = 0.35 + 0.6 * strand(r, w), abs(r), 0.5
    peck = 0.1 + 0.1 * noise(x, y, 0.03, 0.03, 16) + 0.05 * noise(x, y, 0.015, 0.015, 17)
    if h <= 0:
        h = peck
    return h, 1, (x / 2, y / 2), smoothstep(abs(d - w), 0.035, 0.0) * 0.7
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
    a, b, sk = uv[0] * L, uv[1] * W, 5975 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 5975) < 0.0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 5975))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 5975))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 5975) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 5975) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 5975) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 12 * (0.75 + 0.5 * rnd(me, 7, 5975)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 5975) < 0.6:
            ca, cb = L * rnd(me, 13 + k, 5975), W * (0.1 + 0.8 * rnd(me, 16 + k, 5975)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 5975))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=7593).value, tile_random(t.id, seed=6931).value
soft = fbm(freq=4, octaves=8, gain=0.62, seed=3998)
line = w.grain
body = ramp(line, [(0.0, "#5c4027"), (0.33, "#7e5c3a"), (0.67, "#9c7850"), (1.0, "#b59369")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=3569)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
rub  = curvature(t.height, radius=0.01).convex * wear
body = mix(body, body * 0.7 + 0.2, rub.clamp() * 0.7)
material(relief=0.022, tile_size=0.5, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.36 + 0.14 * (1 - line), height=t.height + 0.03 * w.height))
