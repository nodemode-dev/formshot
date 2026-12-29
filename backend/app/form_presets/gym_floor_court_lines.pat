# Sports hall floor, 3 m across: pale maple strips under glossy lacquer, blue, red and black court lines crossing, rubber scuffs
scuffs= 0.35  # shoe marks
gloss = 0.6  # gloss of the lacquer
@pixel(units=30, out="height id uv")
def strip(x, y):
    j = floor(y)
    v = y - j
    z = x / 7.5 + rnd(j, 1, 51)
    i = floor(z)
    a = z - i
    e = min(min(v, 1 - v), min(a, 1 - a) * 7.5)
    return smoothstep(e, 0.01, 0.07), 1 + i % 4 + 4 * j, (a, v)
t    = strip()
@pixel(units=1, out="blue red black")
def court(x, y):
    r = hypot(x - 0.35, y - 0.55)
    q = hypot(x - 1.05, y - 0.1)
    b = max(abs(r - 0.33) < 0.017, abs(y - 0.55) < 0.017)
    c = max(abs(x - 0.82) < 0.017, (abs(y - 0.19) < 0.017) * (x > 0.82))
    return b, c, (abs(r - 0.12) < 0.011) + (abs(x - 0.08) < 0.011)
c    = court()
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
    a, b, sk = uv[0] * L, uv[1] * W, 9203 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 9203) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 9203))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 9203))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 9203) - 0.5) - near + 0.1 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.2 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 9203) + 0.52 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 9203) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 9203)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 9203) < 0:
            ca, cb = L * rnd(me, 13 + k, 9203), W * (0.1 + 0.8 * rnd(me, 16 + k, 9203)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 9203))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.362 * fine - 0.14 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.21 * fine - 0.5 * pore * 0.35 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=3954).value, tile_random(t.id, seed=7120).value
skid = scratches(count=int(140 * scuffs + 1), bundle_size=5, bundle_width=0.008, fan=3, length=(0.02, 0.1), width=0.002, angle_spread=360, curve=0.5, breakup=0.5, seed=2134)
dull = fbm(freq=4, octaves=7, gain=0.62, seed=7763).smoothstep(0.45, 0.75) * scuffs
wood = ramp(w.grain, [(0, "#b98a55"), (0.5, "#d8b47e"), (1, "#ecd3a6")]) * (0.78 + 0.34 * r) * mix("#f2e0cc", "#ffffff", q)
wood = mix(wood, mix("#2f5fa0", "#3a6cb0", r), c.blue.clamp())
wood = mix(wood, mix("#b0332b", "#c0443a", r), c.red.clamp())
wood = mix(wood, "#26272a", c.black.clamp())
wood = mix(wood, "#3a3532", skid * 0.55)
material(relief=0.0008, tile_size=3, base=surface(albedo=mix("#5a4027", wood, t.height), roughness=0.42 - 0.32 * gloss + 0.35 * dull + 0.2 * skid + 0.2 * (1 - t.height), height=0.8 * t.height + 0.04 * r + 0.03 * w.height))
