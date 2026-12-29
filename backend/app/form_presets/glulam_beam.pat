# Glued laminated beam, 36 cm across: spruce lamellas stacked with thin glue lines, boards joined end to end by zigzag fingers
vary = 0.5  # how much one piece differs from the next
grain= 0.6  # contrast of the grain
@pixel(units=8, out="height id uv glue kind")
def lay(x, y):
    x, y = (x + 0.4) % 8, (y + 0.5) % 8
    j = floor(y)
    v = y - j
    z = x / 8 + rnd(j, 1, 91)
    tooth = abs((v * 7) % 1 - 0.5) * 2
    m = 0
    e = 9
    for k in range(2):
        s = z - 0.5 * k - 0.12 * (rnd(j, 2 + k, 91) - 0.5) - 0.017 * tooth
        c = s - round(s)
        e = min(e, abs(c) * 8 * 0.35)
        m += floor(s + 0.5 * k)
    f = z * 2 - floor(z * 2)
    return smoothstep(min(v, 1 - v), 0.004, 0.03), 1 + j + 8 * (m % 2), (f, v), max(smoothstep(e, 0.02, 0.006), smoothstep(min(v, 1 - v), 0.022, 0.01)), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 3474 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 3474) < 0.25:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 3474))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 3474))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 3474) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 3474) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 3474) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 4 * (0.75 + 0.5 * rnd(me, 7, 3474)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 3474) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 3474), W * (0.1 + 0.8 * rnd(me, 16 + k, 3474)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 3474))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=5792).value, tile_random(t.id, seed=414).value
line = (0.5 + (w.grain - 0.5) * (0.5 + 0.8 * grain)).clamp()
body = ramp(line, [(0.0, "#b98d56"), (0.33, "#d1ab76"), (0.67, "#e0c294"), (1.0, "#ebd6b1")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
body = mix(body, "#7d4f27", t.glue * 0.7)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0008, tile_size=0.36, base=surface(albedo=mix("#8a6236", body, face), roughness=mix(0.9, 0.6 + 0.12 * (1 - line), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
