# Monticello style parquet, 1.6 m across: dark cherry squares set in pale beech frames, laid on the diagonal
vary = 0.5  # how much one piece differs from the next
seams= 0.4  # old dirt and wax in the joints
@pixel(units=4, out="height id uv kind")
def lay(x, y):
    x, y = (x + 0.37) % 4, (y + 0.29) % 4
    p, q = (x + y) / 2, (x - y) / 2
    i, j = floor(p), floor(q)
    u, v = p - i - 0.5, q - j - 0.5
    me = 1 + (i + j + 8) % 4 + 4 * ((i - j + 8) % 4)
    big = max(abs(u), abs(v))
    if big < 0.32:
        return smoothstep(0.32 - big, 0.002, 0.012), me, (u / 0.64 + 0.5, v / 0.64 + 0.5), 1
    k = 0
    if abs(u) > abs(v):
        k = 1
        u, v = v, u
    e = min(min(big - 0.32, 0.5 - big), (abs(v) - abs(u)) * 0.7)
    return smoothstep(e, 0.002, 0.012), 20 + me * 4 + 2 * k + (v > 0), (u + 0.5, abs(v) / 0.18 - 1.7778), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 5372 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 5372) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 5372))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 5372))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 5372) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 5372) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 5372) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 5372)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 5372) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 5372), W * (0.1 + 0.8 * rnd(me, 16 + k, 5372)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 5372))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=470).value, tile_random(t.id, seed=1968).value
soft = fbm(freq=3, octaves=8, gain=0.58, seed=609)
line = w.grain
body = ramp(line, [(0.0, "#a8764f"), (0.33, "#c39269"), (0.67, "#d4a980"), (1.0, "#e0bd98")])
body = mix(body, ramp(line, [(0.0, "#713822"), (0.33, "#934f31"), (0.67, "#ae6a43"), (1.0, "#c28559")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
dirt = (1 - t.height.blur(0.004)).smoothstep(0.02, 0.6) * soft.smoothstep(0.25, 0.6) * seams
body = mix(body, "#33241a", dirt)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.6, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.36 + 0.14 * (1 - line) + 0.2 * dirt, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
