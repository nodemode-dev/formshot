# Bobbin-turned spindles, 60 cm across: rows of lathe-turned posts, balls and fillets one above another, dark hollows between
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=5, out="height id uv joint")
def lay(x, y):
    i = floor(x)
    u = x - i - 0.5
    z = (y + 0.5 * (i % 2)) / 1.25
    f = z - floor(z)
    w = 0.13
    b = abs(f - 0.5) * 1.25
    w = max(w, sqrt(max(0.44 ** 2 - (b / 0.36 * 0.44) ** 2, 0)))
    g = min(abs(b - 0.42), abs(b - 0.52))
    w = max(w, 0.27 * sqrt(max(1 - (g / 0.045) ** 2, 0)))
    w = max(w, 0.17 * (b > 0.36))
    h = sqrt(max(w * w - u * u, 0)) / 0.44
    return h, 1 + i, (y / 5, asin(clamp(u / w, -1, 1)) / 3.14159 + 0.5), smoothstep(abs(u) - w, -0.012, 0.004)
t    = lay()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    L, W = 1, 0.12
    a, b, sk = uv[0] * L, uv[1] * W, 6480 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 6480) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 6480))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 6480))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 6480) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 6480) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 6480) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 6480)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 6480) < 0:
            ca, cb = L * rnd(me, 13 + k, 6480), W * (0.1 + 0.8 * rnd(me, 16 + k, 6480)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 6480))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=282).value, tile_random(t.id, seed=7140).value
line = w.grain
body = ramp(line, [(0.0, "#5a402c"), (0.33, "#7b5a40"), (0.67, "#977353"), (1.0, "#b18e6b")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=3631)
body = body * (0.8 + 0.4 * d.tone)
material(relief=0.09, tile_size=0.6, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=(0.2 + 0.07 * (1 - line)) * (1.45 - gloss), height=t.height + 0.012 * w.height))
