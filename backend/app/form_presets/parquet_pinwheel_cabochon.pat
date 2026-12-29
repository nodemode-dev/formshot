# Pinwheel parquet with cabochons, 1.2 m across: four blocks turning round a small ebony square, ash and walnut by turns
vary = 0.5  # how much one piece differs from the next
seams= 0.4  # old dirt and wax in the joints
@pixel(units=6, out="height id uv kind")
def lay(x, y):
    x, y = (x + 0.3) % 6, (y + 0.25) % 6
    i, j = floor(x), floor(y)
    u, v = x - i - 0.5, y - j - 0.5
    c = 0.14
    big = max(abs(u), abs(v))
    me = 1 + 8 * (i + 6 * j)
    if big < c:
        return smoothstep(c - big, 0.006, 0.02), me, (u / c / 2 + 0.5, v / c / 2 + 0.5), 2
    for k in range(4):
        if v < -c and u < c:
            return smoothstep(min(min(v + 0.5, -c - v), min(u + 0.5, c - u)), 0.006, 0.02), me + 1 + k, ((u + 0.5) / 0.64, (v + 0.5) / 0.36), (i + j) % 2
        u, v = v, -u
    return 0, me, (0.5, 0.5), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 3750 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 3750) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 3750))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 3750))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 3750) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 3750) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 3750) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 3750)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 3750) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 3750), W * (0.1 + 0.8 * rnd(me, 16 + k, 3750)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 3750))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=420).value, tile_random(t.id, seed=5010).value
soft = fbm(freq=5, octaves=8, gain=0.66, seed=4711)
line = w.grain
body = ramp(line, [(0.0, "#b0916a"), (0.33, "#cbb088"), (0.67, "#dcc6a1"), (1.0, "#e8d6b7")])
body = mix(body, ramp(line, [(0.0, "#38241a"), (0.33, "#553828"), (0.67, "#6f4e39"), (1.0, "#8a674c")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#231d1a"), (0.33, "#2e2723"), (0.67, "#3b332d"), (1.0, "#4a4038")]), t.kind.threshold(1.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
dirt = (1 - t.height.blur(0.004)).smoothstep(0.02, 0.6) * soft.smoothstep(0.25, 0.6) * seams
body = mix(body, "#33241a", dirt)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.2, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.3 + 0.1 * (1 - line) + 0.2 * dirt, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
