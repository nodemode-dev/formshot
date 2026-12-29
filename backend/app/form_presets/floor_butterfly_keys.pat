# Boards with butterfly keys, 1.6 m across: wide walnut planks held together across the joints by pale dovetail keys
grain= 0.6  # contrast of the grain
wear = 0.35  # where feet have worn it pale
@pixel(units=6, out="height id uv kind")
def lay(x, y):
    x, y = (x + 0.37) % 6, (y + 0.45) % 6
    n = floor(y + 0.5)
    v = y - n
    s = x / 2 + 0.5 * (n % 2) + 0.12 * (rnd(n % 6, 1, 70) - 0.5)
    m = floor(s)
    u = (s - m - 0.5) * 2
    k = 0.085 + 0.36 * abs(v)
    c = min((k - abs(u)) * 0.94, 0.34 - abs(v))
    n0 = floor(y)
    f = y - n0
    if c > 0:
        return 0.93 * smoothstep(c, 0.004, 0.02) + 0.07, 100 + m % 3 + 3 * (n % 6), (v + 0.5, u + 0.5), 1
    z = (x + 6 * rnd(n0, 2, 70)) / 6
    q = floor(z)
    return smoothstep(min(min(f, 1 - f), min(-c, min(z - q, q + 1 - z) * 6)), 0.004, 0.03), 1 + n0 % 6, (z - q, f), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 2637 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 2637) < 0.2:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 2637))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 2637))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 2637) - 0.5) - near + 0.125 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.25 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 2637) + 0.65 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 2637) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 8 * (0.75 + 0.5 * rnd(me, 7, 2637)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 2637) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 2637), W * (0.1 + 0.8 * rnd(me, 16 + k, 2637)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 2637))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=859).value, tile_random(t.id, seed=7545).value
soft = fbm(freq=6, octaves=8, gain=0.66, seed=4128)
line = (0.5 + (w.grain - 0.5) * (0.5 + 0.8 * grain)).clamp()
body = ramp(line, [(0.0, "#38241a"), (0.33, "#553828"), (0.67, "#6f4e39"), (1.0, "#8a674c")])
body = mix(body, ramp(line, [(0.0, "#bd9a6c"), (0.33, "#d3b387"), (0.67, "#e2c8a0"), (1.0, "#ecd9b8")]), t.kind.threshold(0.5))
body = body * (1 + 0.45 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
walk = soft.smoothstep(0.42, 0.72) * wear
body = mix(body, body * 0.6 + 0.22, walk * 0.6)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.6, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.44 + 0.12 * (1 - line) + 0.28 * walk, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
