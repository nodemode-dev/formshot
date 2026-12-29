# Chalet balcony boards, 1.2 m across: upright larch boards with hearts, tulips and drops sawn out where two boards meet
dark  = 0.4  # how brown the sun has burnt it
@pixel(units=6, out="hole id uv e")
def saw(x, y):
    i = round(x)
    u = abs(x - i)
    v = y % 6
    q = v - 1.2
    c = (hypot(u - 0.13, q) - 0.17)
    c = min(c, max((u + q * 0.85 - 0.3) * 0.74, -q))
    c = min(c, hypot(u * 1.5, (v - 2.35) * 0.55 + 0.12 * (v > 2.35) * 0) - 0.2)
    c = min(c, max(hypot(u + 0.12, (v - 3.7) * 0.7) - 0.3, u - 0.2))
    c = min(c, max(hypot(u - 0.24, (v - 3.45) * 0.8) - 0.15, 0.09 - u))
    c = min(c, hypot(u, v - 4.75) - 0.13)
    c = min(c, hypot(u, v - 5.3) - 0.08)
    c = min(c, u - 0.022)
    j = floor(x)
    return c, 1 + j, (y / 6, x - j), c
s    = saw()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = s.id, s.uv
    dx, dy = texel, texel
    if s.id(x + dx, y) != me:
        dx = -dx
    if s.id(x, y + dy) != me:
        dy = -dy
    p, q = s.uv(x + dx, y), s.uv(x, y + dy)
    p, q = p - uv, q - uv
    p, q = p - round(p), q - round(q)
    L = 2 ** (round(-2.8854 * log(max(hypot(p[0] / dx, q[0] / dy), 0.02))) / 2)
    W = 2 ** (round(-2.8854 * log(max(hypot(p[1] / dx, q[1] / dy), 0.02))) / 2)
    a, b, sk = uv[0] * L, uv[1] * W, 4151 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4151) < 0.35:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4151))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4151))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4151) - 0.5) - near + 0.113 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.225 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4151) + 0.585 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4151) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 4151)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4151) < 0.25:
            ca, cb = L * rnd(me, 13 + k, 4151), W * (0.1 + 0.8 * rnd(me, 16 + k, 4151)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4151))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.625 * fine - 0.28 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.42 * fine - 0.5 * pore * 0.7 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(s.id, seed=8752).value
soft = fbm(freq=4, octaves=7, gain=0.62, seed=3818)
top  = s.e.smoothstep(-0.005, 0.012)
warm = ramp(w.grain, [(0, "#a4652f"), (0.5, "#c78d4f"), (1, "#dfb478")])
burn = ramp(w.grain, [(0, "#3f2415"), (0.5, "#6b4124"), (1, "#8f5f38")])
wood = mix(warm, burn, (dark * 1.6 * soft + 0.4 * dark * r).clamp()) * (0.82 + 0.3 * r)
wood = mix(mix(wood, "#3a2012", (0.6 * w.knots + 0.7 * w.checks).clamp()), "#4a2c18", s.e.smoothstep(0.05, 0.005) * 0.5)
material(relief=0.03, tile_size=1.2, base=surface(albedo=mix("#251d18", wood, top), roughness=0.72 + 0.1 * (1 - w.grain), height=top * (0.85 + 0.08 * w.height + 0.05 * r) * (0.94 + 0.06 * s.e.smoothstep(0, 0.05))))
