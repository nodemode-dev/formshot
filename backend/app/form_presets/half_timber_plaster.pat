# Half-timbered wall, 3.2 m across: black oak posts, rails and crossed braces pegged together round cream plaster panels
cracks_= 0.35  # cracks and stains in the plaster
grey  = 0.35  # weathering of the oak
@pixel(units=4, out="height id uv peg gap")
def frame(x, y):
    wob = 0.02 * fbm(x, y, 0.8, 0.8, 31, 4)
    e, me, a, b, lv = -9, 0, 0, 0, 0
    r = abs(y - 2 * round(y / 2)) + wob
    if 0.15 - r > e:
        e, me, a, b, lv = 0.15 - r, 1 + round(y / 2) % 2, x / 4, (y - 2 * round(y / 2)) * 3.3 + 0.5, 1
    i = round(x)
    w = 0.12 + 0.03 * (i % 2)
    c = w - abs(x - i) - wob
    if c > e:
        e, me, a, b, lv = c, 10 + i % 4 + 4 * floor(y / 2), y / 4, (x - i) * 3.5 + 0.5, 1
    p, q = x - floor(x) - 0.5, (y % 2 - 1) / 1.9
    if (floor(x) + floor(y / 2)) % 2 < 0.5:
        for s in range(2):
            k = 1 - 2 * s
            c = 0.1 - abs(p - k * q) * 0.88 - wob
            if c > 0 and (e < 0):
                e, me, a, b, lv = c, 30 + s + 2 * floor(x) + 8 * floor(y / 2), q + 0.5, (p - k * q) * 4.4 + 0.5, 0.9 - 0.06 * s
            elif e < 0:
                e = max(e, c)
    u, v = x - i, y - 2 * round(y / 2)
    peg = smoothstep(min(hypot(u - 0.05, v - 0.06), hypot(u + 0.05, v + 0.05)), 0.026, 0.018)
    return lv * smoothstep(e, 0, 0.03), me, (a, b), peg, e
t    = frame()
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
    a, b, sk = uv[0] * L, uv[1] * W, 4149 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4149) < 0.15:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4149))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4149))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4149) - 0.5) - near + 0.113 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.225 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4149) + 0.585 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4149) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 4149)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4149) < 0.7:
            ca, cb = L * rnd(me, 13 + k, 4149), W * (0.1 + 0.8 * rnd(me, 16 + k, 4149)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4149))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.775 * fine - 0.36 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.54 * fine - 0.5 * pore * 0.9 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(t.id, seed=4027).value
top  = t.gap.smoothstep(0, 0.012)
d    = fine_detail(size=0.02, specks=0.35, pits=0.25, cracks=0.4 * cracks_, seed=901)
slow = fbm(freq=5, octaves=8, gain=0.63, seed=4719)
net  = fractures(scale=6, width=0.0025, seed=6818).depth * (slow - 0.35 + 0.5 * cracks_).smoothstep(0.1, 0.35)
oak  = ramp(w.grain, [(0, "#2a211c"), (0.5, "#40342b"), (1, "#5f5043")]) * (0.8 + 0.4 * r)
oak  = mix(mix(oak, ramp(w.grain, [(0, "#5a524a"), (1, "#989084")]), grey * slow.smoothstep(0.3, 0.7)), "#211915", (0.8 * w.checks + 0.6 * t.peg).clamp())
wall = mix("#d8cbb0", "#ebe1ca", slow) * (0.78 + 0.4 * d.tone)
rim  = t.gap.smoothstep(-0.12, 0) * (1 - top)
wall = mix(mix(wall, "#8f7f68", rim * 0.45 * d.tint), "#6d6152", net * 0.8)
material(relief=0.02, tile_size=3.2, base=surface(albedo=mix(wall, oak, top), roughness=0.9 - 0.06 * top, height=mix(0.45 + 0.08 * slow + 0.03 * d.height - 0.1 * net, 0.55 + 0.3 * t.height + 0.08 * w.height + 0.03 * r + 0.04 * t.peg, top)))
