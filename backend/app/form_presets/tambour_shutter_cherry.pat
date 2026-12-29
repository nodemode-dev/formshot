# Tambour shutter, 40 cm across: slim rounded slats glued to canvas so that the door rolls round a corner, roll-top desk front
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
wear = 0.35  # where feet have worn it pale
@pixel(units=16, out="height id uv joint")
def lay(x, y):
    x, y = (x + 0) % 16, (y + 0.5) % 16
    i = floor(y)
    v = (y - i - 0.5) / 0.46
    h = sqrt(max(1 - v * v, 0))
    return 0.9 * h + 0.03 * rnd(i, 1, 14) + 0.05 * smoothstep(abs(v), 0.96, 1.05) * noise(x, y, 0.16, 0.16, 15), 1 + i, (x / 16, y - i), smoothstep(abs(v), 0.93, 1.02) * 0.9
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
    a, b, sk = uv[0] * L, uv[1] * W, 4318 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4318) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4318))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4318))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4318) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4318) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4318) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 1 * (0.75 + 0.5 * rnd(me, 7, 4318)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4318) < 0:
            ca, cb = L * rnd(me, 13 + k, 4318), W * (0.1 + 0.8 * rnd(me, 16 + k, 4318)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4318))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=6140).value, tile_random(t.id, seed=8114).value
line = w.grain
body = ramp(line, [(0.0, "#713822"), (0.33, "#934f31"), (0.67, "#ae6a43"), (1.0, "#c28559")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=602)
body = body * (0.8 + 0.4 * d.tone)
rub  = curvature(t.height, radius=0.01).convex * wear
body = mix(body, body * 0.7 + 0.2, rub.clamp() * 0.7)
material(relief=0.024, tile_size=0.4, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=(0.36 + 0.14 * (1 - line)) * (1.45 - gloss), height=t.height + 0.03 * w.height))
