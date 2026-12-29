# Adzed oak beam, 80 cm across: overlapping shallow scoops left by a hand adze, soot dark and rubbed bright on the ridges
age  = 0.5  # dark wax and dirt in the hollows
wear = 0.55  # where feet have worn it pale
@pixel(units=8, out="height id uv joint")
def lay(x, y):
    a = scoop(x + 0.25 * noise(x, y, 2, 2, 18), y, 1.5, 1.05, 19, 1.4, 0.9)
    return 0.25 + 0.62 * a, 1, (x / 8, y / 8), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 6869 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 6869) < 1:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 6869))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 6869))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 6869) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 6869) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 6869) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 12 * (0.75 + 0.5 * rnd(me, 7, 6869)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 6869) < 1:
            ca, cb = L * rnd(me, 13 + k, 6869), W * (0.1 + 0.8 * rnd(me, 16 + k, 6869)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 6869))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.625 * fine - 0.28 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.42 * fine - 0.5 * pore * 0.7 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=6723).value, tile_random(t.id, seed=2641).value
soft = fbm(freq=6, octaves=7, gain=0.62, seed=6184)
line = w.grain
body = ramp(line, [(0.0, "#5a3a20"), (0.33, "#7f5630"), (0.67, "#9c7044"), (1.0, "#b48a5c")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=3332)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
rub  = curvature(t.height, radius=0.01).convex * wear
body = mix(body, body * 0.7 + 0.2, rub.clamp() * 0.7)
material(relief=0.022, tile_size=0.8, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.36 + 0.14 * (1 - line), height=t.height + 0.05 * w.height))
