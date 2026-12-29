# Cross-laminated timber edge, 50 cm across: thick boards crossing layer by layer, long grain between rows of ringed ends
vary = 0.5  # how much one piece differs from the next
grain= 0.6  # contrast of the grain
@pixel(units=6, out="height id uv kind ring")
def lay(x, y):
    x, y = (x + 0.4) % 6, (y + 0.75) % 6
    j = floor(y / 1.5)
    v = (y - 1.5 * j) / 1.5
    if j % 2 < 0.5:
        return smoothstep(min(v, 1 - v) * 1.5, 0.004, 0.03), 1 + j, (x / 6, v), 0, 0
    z = x / 3 + 0.37 * j
    i = floor(z)
    u = z - i
    me = 10 + i % 2 + 2 * j
    a, b = (u - 0.5) * 3 - 0.8 * (rnd(me, 1, 101) - 0.5), v * 1.5 - 2.3 + 3.4 * (rnd(me, 2, 101) > 0.5)
    r = (hypot(a, b) + 0.05 * noise(x, y, 1, 1, 102)) * 6.5
    f = r - floor(r)
    return smoothstep(min(min(u, 1 - u) * 3, min(v, 1 - v) * 1.5), 0.004, 0.03), me, (0.5 + 0.02 * (u - 0.5), v), 1, smoothstep(f, 0.1, 0.8) * (1 - smoothstep(f, 0.86, 1))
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
    a, b, sk = uv[0] * L, uv[1] * W, 4355 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4355) < 0.2:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4355))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4355))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4355) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4355) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4355) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 6 * (0.75 + 0.5 * rnd(me, 7, 4355)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4355) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 4355), W * (0.1 + 0.8 * rnd(me, 16 + k, 4355)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4355))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.55 * fine - 0.24 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.36 * fine - 0.5 * pore * 0.6 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=2813).value, tile_random(t.id, seed=8671).value
line = (0.5 + (w.grain - 0.5) * (0.5 + 0.8 * grain)).clamp()
body = ramp(line, [(0.0, "#8d5530"), (0.33, "#b1764a"), (0.67, "#c99565"), (1.0, "#dcb185")])
body = mix(body, ramp(line, [(0.0, "#c79a63"), (0.33, "#d0a56f"), (0.67, "#d8b07a"), (1.0, "#e0bb88")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
body = mix(body, body * "#8f5530", t.ring * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0012, tile_size=0.5, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.76 + 0.1 * (1 - line), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
