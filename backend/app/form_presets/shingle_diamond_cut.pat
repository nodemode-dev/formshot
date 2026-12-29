# Diamond-cut shingles, 1.5 m across: pointed cedar shingles lying like arrowheads, red-brown turning grey
vary = 0.7  # how much one piece differs from the next
sun  = 0.5  # bleached by the sun
@pixel(units=8, out="height id uv joint row")
def lay(x, y):
    X = x * 7 / 8
    j = floor(y) - 1
    h, me, a, d = 0, 0, 0, 9
    for k in range(4):
        jj = j % 8
        s = X + 0.5 * (j % 2) + 0.13 * (rnd(jj, 1, 51) - 0.5)
        i = floor(s)
        u = s - i
        n = i % 7 + 7 * jj
        t_ = abs(u - 0.5) * 2
        end = j + 1.02 + 0.05 * (rnd(n, 2, 51) - 0.5) - (0.62 * t_)
        if y < end and min(u, 1 - u) > 0.018:
            d, a, me = end - y, u, 1 + n
            h = 0.92 - 0.3 * d + 0.07 * rnd(n, 3, 51) + 0.04 * (rnd(n, 4, 51) - 0.5) * (u - 0.5)
            break
        j += 1
    side = min(a, 1 - a)
    return h, me, (clamp(d / 2.2, 0, 1), a), smoothstep(min(side - 0.018, d), 0.03, 0.004), (me - 1) / 56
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
    a, b, sk = uv[0] * L, uv[1] * W, 1941 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 1941) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 1941))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 1941))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 1941) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 1941) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 1941) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 1941)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 1941) < 0.15:
            ca, cb = L * rnd(me, 13 + k, 1941), W * (0.1 + 0.8 * rnd(me, 16 + k, 1941)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 1941))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.775 * fine - 0.36 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.54 * fine - 0.5 * pore * 0.9 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=6571).value, tile_random(t.id, seed=8401).value
line = w.grain
body = ramp(line, [(0.0, "#6b3220"), (0.33, "#8f4c31"), (0.67, "#ac6a48"), (1.0, "#c38663")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=2222)
body = body * (0.8 + 0.4 * d.tone)
pale = fbm(freq=2, octaves=6, gain=0.6, seed=8841).smoothstep(0.3, 0.65) * sun
body = mix(body, mix("#8f8779", "#c4bbaa", line), pale * 0.8)
material(relief=0.03, tile_size=1.5, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.76 + 0.1 * (1 - line) + 0.2 * pale, height=t.height + 0.05 * w.height))
