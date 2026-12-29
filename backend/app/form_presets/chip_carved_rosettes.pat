# Chip-carved rosettes, 40 cm across: six-petalled compass flowers and borders of tiny triangles cut with a knife, folk boxes and spoon racks
age  = 0.4  # dark wax and dirt in the hollows
wear = 0.35  # where feet have worn it pale
@pixel(units=3, out="height id uv joint")
def lay(x, y):
    x, y = (x + 0.25) % 3, (y + 0.25) % 3
    i, j = floor(x), floor(y)
    u, v = x - i - 0.5, y - j - 0.5
    r = hypot(u, v)
    cut = 0
    R = 0.36
    if r < R:
        for k in range(6):
            a = 1.047198 * k
            p, q = u * cos(a) + v * sin(a), v * cos(a) - u * sin(a)
            lens = R - hypot(p - R / 2, abs(q) + R * 0.866)
            cut = max(cut, lens * 17)
            w = 0.05 - hypot(p * 0.5 - q * 0.866 - 0.27, p * 0.866 + q * 0.5)
            cut = max(cut, w * 9)
    s = atan2(v, u) / 6.28319 * 24
    f = abs(s - round(s))
    if r > 0.375 and r < 0.455:
        cut = max(cut, min((r - 0.375), (0.455 - r - f * 0.15)) * 14)
    e = max(abs(u), abs(v))
    t_ = u
    if abs(u) > abs(v):
        t_ = v
    g = abs(t_ * 8 - round(t_ * 8))
    c = hypot(abs(u) - 0.5, abs(v) - 0.5)
    if c < 0.2:
        cut = max(cut, min(0.2 - c, min(abs(abs(u) - 0.5), abs(abs(v) - 0.5)) - 0.02) * 6)
        cut = cut * (c > 0.02)
    return 1 - clamp(cut, 0, 1) * 0.85, 1 + i + 3 * j, (x / 3, y / 3), smoothstep(cut, 0.0, 0.12) * smoothstep(cut, 0.3, 0.1) * 0.35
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
    a, b, sk = uv[0] * L, uv[1] * W, 4419 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4419) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4419))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4419))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4419) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4419) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4419) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 9 * (0.75 + 0.5 * rnd(me, 7, 4419)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4419) < 0:
            ca, cb = L * rnd(me, 13 + k, 4419), W * (0.1 + 0.8 * rnd(me, 16 + k, 4419)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4419))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.362 * fine - 0.14 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.21 * fine - 0.5 * pore * 0.35 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=7349).value, tile_random(t.id, seed=55).value
soft = fbm(freq=4, octaves=8, gain=0.58, seed=3426)
line = w.grain
body = ramp(line, [(0.0, "#99644a"), (0.33, "#b48064"), (0.67, "#c9987b"), (1.0, "#d9ae92")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=2600)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
rub  = curvature(t.height, radius=0.01).convex * wear
body = mix(body, body * 0.7 + 0.2, rub.clamp() * 0.7)
material(relief=0.02, tile_size=0.4, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.36 + 0.14 * (1 - line), height=t.height + 0.03 * w.height))
