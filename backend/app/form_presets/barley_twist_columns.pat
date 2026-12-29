# Barley twist columns, 80 cm across: thick posts turned into double spirals like sugar sticks, left hand and right hand in pairs
age  = 0.4  # dark wax and dirt in the hollows
wear = 0.35  # where feet have worn it pale
@pixel(units=4, out="height id uv joint")
def lay(x, y):
    i = floor(x)
    u = (x - i - 0.5) / 0.47
    s = 1 - 2 * (i % 2)
    a = asin(clamp(u, -1, 1)) / 3.14159
    p = y * 1 + s * a
    f = abs(p - round(p)) * 2
    k = 0.72 + 0.28 * sqrt(max(1 - ((f) / 0.98) ** 2, 0))
    r = k * 0.98
    h = sqrt(max(r * r - u * u, 0))
    q = floor(p + 0.5)
    return h, 1 + i + 4 * (q % 2), (y / 4, a + 0.5), smoothstep(abs(u) - r, -0.03, 0.0) + 0.6 * smoothstep(f, 0.93, 1)
t    = lay()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    L, W = 1, 0.18
    a, b, sk = uv[0] * L, uv[1] * W, 2907 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 2907) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 2907))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 2907))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 2907) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 2907) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 2907) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 2907)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 2907) < 0.1:
            ca, cb = L * rnd(me, 13 + k, 2907), W * (0.1 + 0.8 * rnd(me, 16 + k, 2907)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 2907))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=8549).value, tile_random(t.id, seed=6239).value
soft = fbm(freq=4, octaves=7, gain=0.58, seed=5490)
line = w.grain
body = ramp(line, [(0.0, "#5a3a20"), (0.33, "#7f5630"), (0.67, "#9c7044"), (1.0, "#b48a5c")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=6212)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
rub  = curvature(t.height, radius=0.01).convex * wear
body = mix(body, body * 0.7 + 0.2, rub.clamp() * 0.7)
material(relief=0.11, tile_size=0.8, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.36 + 0.14 * (1 - line), height=t.height + 0.012 * w.height))
