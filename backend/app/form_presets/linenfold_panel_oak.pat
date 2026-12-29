# Linenfold panelling, 1.2 m across: Tudor oak panels carved like hanging cloth in upright pleats with scalloped hems
vary = 0.5  # how much one piece differs from the next
age  = 0.55  # dark wax and dirt in the hollows
@pixel(units=6, out="height id uv joint")
def lay(x, y):
    i, j = floor(x / 2), floor(y / 3)
    u, v = x - 2 * i - 1, y - 3 * j - 1.5
    a, b = 1 - abs(u), 1.5 - abs(v)
    me = 1 + i + 3 * j
    if a < 0.16:
        return 0.95 - 0.12 * smoothstep(a, 0.12, 0.16), 20 + round(x / 2) % 3, (y / 6, (x - 2 * round(x / 2)) * 3 + 0.5), smoothstep(abs(a - 0.16), 0.02, 0.005)
    if b < 0.17:
        return 0.95 - 0.12 * smoothstep(b, 0.13, 0.17), 30 + i + 3 * (round(y / 3) % 2), (u / 2 + 0.5, (y - 3 * round(y / 3)) * 2.8 + 0.5), smoothstep(abs(b - 0.17), 0.02, 0.005) + smoothstep(abs(a - 0.16), 0.02, 0.005)
    w = u / 0.8
    f = abs(w)
    fold = 0.75 * exp(-(f * 5) ** 2) + 0.62 * exp(-((f - 0.42) * 8) ** 2) + 0.55 * exp(-((f - 0.76) * 9) ** 2) + 0.12 * cos(f * 34)
    end = 1.27 + 0.05 * cos(f * 15) + 0.05 * exp(-(f * 5) ** 2) - 0.03 * f
    hem = end - 0.09
    c = end - abs(v)
    if c < 0:
        return 0.12, 40 + me, (v / 3 + 0.5, w * 0.5 + 0.5), smoothstep(c, -0.03, 0) * 0.8
    e = min((0.93 - f) * 0.8, c)
    h = (0.3 + 0.5 * fold) * smoothstep(e, 0, 0.03) + 0.12 * (1 - smoothstep(e, 0, 0.03))
    h -= 0.07 * smoothstep(abs(abs(v) - hem), 0.016, 0.006)
    return h, me, (v / 3 + 0.5, w * 0.5 + 0.5), smoothstep(abs(e), 0.012, 0.0) * 0.6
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
    a, b, sk = uv[0] * L, uv[1] * W, 7519 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 7519) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 7519))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 7519))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 7519) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 7519) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 7519) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 6 * (0.75 + 0.5 * rnd(me, 7, 7519)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 7519) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 7519), W * (0.1 + 0.8 * rnd(me, 16 + k, 7519)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 7519))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=2881).value, tile_random(t.id, seed=3867).value
soft = fbm(freq=4, octaves=7, gain=0.66, seed=8318)
line = w.grain
body = ramp(line, [(0.0, "#5a3a20"), (0.33, "#7f5630"), (0.67, "#9c7044"), (1.0, "#b48a5c")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=6686)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
material(relief=0.03, tile_size=1.2, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.36 + 0.14 * (1 - line), height=t.height + 0.03 * w.height))
