# Coffered ceiling, 3 m across: deep square coffers between moulded oak beams, stepped mouldings and a carved boss in each
vary = 0.5  # how much one piece differs from the next
age  = 0.4  # dark wax and dirt in the hollows
@pixel(units=3, out="height id uv joint")
def lay(x, y):
    x, y = (x + 0.05) % 3, (y + 0.05) % 3
    i, j = floor(x), floor(y)
    u, v = x - i - 0.5, y - j - 0.5
    me = 1 + 12 * (i + 3 * j)
    k = abs(u) > abs(v)
    if k:
        u, v = v, u
    d = 0.5 - abs(v)
    side = 2 * k + (v > 0)
    r = hypot(u, v)
    if d > 0.33:
        a = atan2(v, u) / 6.28319 * 8
        f = abs(a - round(a)) * 2
        R = 0.11 * (0.7 + 0.3 * (1 - f * f))
        return 0.12 + 0.3 * sqrt(max(1 - (r / R) ** 2, 0)) * (0.75 + 0.25 * f) + 0.12 * smoothstep(r, 0.035, 0.02), me + 9, (u + 0.5, v + 0.5), smoothstep(d, 0.336, 0.33) * 0.5
    h = 1
    if d > 0.09:
        h = 0.86
    if d > 0.105:
        h = 0.8 - 0.28 * smoothstep(d, 0.105, 0.17) + 0.06 * sin((d - 0.105) * 48)
    if d > 0.17:
        h = 0.45
    if d > 0.185:
        h = 0.42 - 0.06 * smoothstep(abs(d - 0.21), 0.02, 0.0) * -1
    if d > 0.235:
        h = 0.2 + 0.14 * smoothstep(d, 0.27, 0.235)
    if d > 0.275:
        h = 0.12
    h += 0.05 * smoothstep(abs(d - 0.02), 0.02, 0.012)
    return h, me + side + 4 * (d > 0.09), (u + 0.5, (d * 6) % 1), smoothstep(abs(abs(v) - abs(u)), 0.004, 0.001) * 0.7 * (d < 0.33)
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
    a, b, sk = uv[0] * L, uv[1] * W, 2448 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 2448) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 2448))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 2448))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 2448) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 2448) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 2448) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 2448)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 2448) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 2448), W * (0.1 + 0.8 * rnd(me, 16 + k, 2448)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 2448))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=3362).value, tile_random(t.id, seed=7436).value
soft = fbm(freq=3, octaves=7, gain=0.58, seed=6813)
line = w.grain
body = ramp(line, [(0.0, "#5a3a20"), (0.33, "#7f5630"), (0.67, "#9c7044"), (1.0, "#b48a5c")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=1799)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
material(relief=0.05, tile_size=3, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.36 + 0.14 * (1 - line), height=t.height + 0.03 * w.height))
