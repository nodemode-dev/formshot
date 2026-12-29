# Gouge-carved panel, 40 cm across: rows of long scooped cuts, each with a crisp ridge to its neighbour, the hand of a sculptor on limewood
age  = 0.4  # dark wax and dirt in the hollows
wear = 0.35  # where feet have worn it pale
@pixel(units=8, out="height id uv joint")
def lay(x, y):
    i = floor(x + 0.12 * noise(x, y, 1.5, 3, 11))
    u = x + 0.12 * noise(x, y, 1.5, 3, 11) - i
    z = y / 2 + 0.5 * (i % 2) + 0.35 * (rnd(i % 8, 1, 12) - 0.5) + 0.05 * u
    j = floor(z)
    f = z - j
    n = i % 8 + 8 * (j % 4)
    a, b = (u - 0.5) * 2, (f - 0.48) * 2.1
    d = a * a + b * b * (1 + 0.15 * b)
    return 0.95 - 0.7 * max(1 - d, 0) * (0.75 + 0.4 * rnd(n, 2, 12)) + 0.02 * noise(a, y, 0.25, 6, 13), 1, (y / 8, x / 8), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 4216 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4216) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4216))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4216))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4216) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4216) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4216) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 9 * (0.75 + 0.5 * rnd(me, 7, 4216)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4216) < 0:
            ca, cb = L * rnd(me, 13 + k, 4216), W * (0.1 + 0.8 * rnd(me, 16 + k, 4216)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4216))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.4 * fine - 0.16 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.24 * fine - 0.5 * pore * 0.4 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=1922).value, tile_random(t.id, seed=8268).value
soft = fbm(freq=3, octaves=6, gain=0.62, seed=469)
line = w.grain
body = ramp(line, [(0.0, "#c39f6f"), (0.33, "#d9ba8c"), (0.67, "#e6cfa8"), (1.0, "#eedfc0")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=2449)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
rub  = curvature(t.height, radius=0.01).convex * wear
body = mix(body, body * 0.7 + 0.2, rub.clamp() * 0.7)
material(relief=0.035, tile_size=0.4, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.6 + 0.12 * (1 - line), height=t.height + 0.03 * w.height))
