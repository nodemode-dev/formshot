# Wave-carved wall panel, 1.2 m across: machine-carved ribs that swell and narrow in flowing dunes, dark oak feature wall
gloss= 0.4  # polish
age  = 0.4  # dark wax and dirt in the hollows
@pixel(units=1, out="height id uv joint")
def lay(x, y):
    s = x * 20 + 2.6 * sin(6.28319 * y) * sin(6.28319 * x) + 1.5 * sin(6.28319 * (2 * y + x)) + 0.8 * cos(6.28319 * (y * 3 - x))
    f = s - floor(s) - 0.5
    d = 0.55 + 0.45 * sin(6.28319 * (y * 1 + x) + 2 * sin(6.28319 * x))
    return (0.35 + 0.35 * d) + (0.2 + 0.25 * d) * (sqrt(max(1 - 3.6 * f * f, 0)) - 0.6), 1, (y, x), 0.3 * smoothstep(abs(f), 0.44, 0.5)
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
    a, b, sk = uv[0] * L, uv[1] * W, 1191 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 1191) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 1191))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 1191))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 1191) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 1191) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 1191) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 22 * (0.75 + 0.5 * rnd(me, 7, 1191)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 1191) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 1191), W * (0.1 + 0.8 * rnd(me, 16 + k, 1191)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 1191))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=5017).value, tile_random(t.id, seed=4267).value
soft = fbm(freq=4, octaves=7, gain=0.62, seed=6662)
line = w.grain
body = ramp(line, [(0.0, "#33271f"), (0.33, "#4a3a2e"), (0.67, "#61503f"), (1.0, "#776450")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=8774)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
material(relief=0.03, tile_size=1.2, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=(0.3 + 0.1 * (1 - line)) * (1.45 - gloss), height=t.height + 0.03 * w.height))
