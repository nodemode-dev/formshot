# Raised panel wall, 1.8 m across: tall fielded panels in mahogany frames, bevelled borders and a small bead, French polished
vary = 0.5  # how much one piece differs from the next
age  = 0.4  # dark wax and dirt in the hollows
gloss= 0.4  # polish
@pixel(units=6, out="height id uv joint")
def lay(x, y):
    i, j = floor(x / 2), floor(y / 3)
    u, v = x - 2 * i - 1, y - 3 * j - 1.5
    a, b = 1 - abs(u), 1.5 - abs(v)
    me = 1 + 8 * (i + 3 * j)
    if a < 0.2:
        return 1, 300 + round(x / 2) % 3, (y / 6, (x - 2 * round(x / 2)) * 2.5 + 0.5), smoothstep(abs(a - 0.2), 0.008, 0.002) * 0.6
    if b < 0.24:
        return 1, 400 + i + 3 * (round(y / 3) % 2), (u / 2 + 0.5, (y - 3 * round(y / 3)) * 2 + 0.5), 0
    d = min(a - 0.2, b - 0.24)
    h = 0.93 + 0.07 * sin(3.14159 * clamp(d / 0.05, 0, 1))
    if d > 0.05:
        h = 0.55
    if d > 0.08:
        h = 0.5 + 0.38 * smoothstep(d, 0.08, 0.3) * 0.9
    if d > 0.3:
        h = 0.96
    return h, me + (d > 0.06), (v / 3 + 0.5, u / 2 + 0.5), smoothstep(abs(d - 0.065), 0.018, 0.006) * 0.7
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
    a, b, sk = uv[0] * L, uv[1] * W, 2953 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 2953) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 2953))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 2953))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 2953) - 0.5) - near + 0.15 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.3 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 2953) + 0.78 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 2953) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 2953)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 2953) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 2953), W * (0.1 + 0.8 * rnd(me, 16 + k, 2953)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 2953))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=6999).value, tile_random(t.id, seed=6493).value
soft = fbm(freq=6, octaves=6, gain=0.66, seed=4596)
line = w.grain
body = ramp(line, [(0.0, "#4d1f15"), (0.33, "#6e2f20"), (0.67, "#8c432d"), (1.0, "#a65c40")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=5007)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
material(relief=0.02, tile_size=1.8, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=(0.2 + 0.07 * (1 - line)) * (1.45 - gloss), height=t.height + 0.03 * w.height))
