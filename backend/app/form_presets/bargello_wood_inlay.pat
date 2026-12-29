# Bargello wood inlay, 60 cm across: columns of graded veneers stepped up and down so that pointed flames run across
vary = 0.3  # how much one piece differs from the next
sun  = 0.15  # bleached by the sun
@pixel(units=24, out="height id uv kind")
def lay(x, y):
    i = floor(x)
    s = 0.5 * abs(i % 12 - 6)
    v = y / 2.4 + s
    j = floor(v)
    u, f = x - i, v - j
    return smoothstep(min(min(u, 1 - u), min(f, 1 - f) * 2.4), 0.0, 0.07), 1 + i + 24 * (j % 10), (f, u), j % 5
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
    a, b, sk = uv[0] * L, uv[1] * W, 6541 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 6541) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 6541))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 6541))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 6541) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 6541) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 6541) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 6541)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 6541) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 6541), W * (0.1 + 0.8 * rnd(me, 16 + k, 6541)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 6541))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.4 * fine - 0.16 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.24 * fine - 0.5 * pore * 0.4 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=8979).value, tile_random(t.id, seed=1017).value
line = w.grain
body = ramp(line, [(0.0, "#38241a"), (0.33, "#553828"), (0.67, "#6f4e39"), (1.0, "#8a674c")])
body = mix(body, ramp(line, [(0.0, "#4d1f15"), (0.33, "#6e2f20"), (0.67, "#8c432d"), (1.0, "#a65c40")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#8a451f"), (0.33, "#b0632f"), (0.67, "#c98348"), (1.0, "#dba168")]), t.kind.threshold(1.5))
body = mix(body, ramp(line, [(0.0, "#5b3a1e"), (0.33, "#86592f"), (0.67, "#ab7d48"), (1.0, "#cba56e")]), t.kind.threshold(2.5))
body = mix(body, ramp(line, [(0.0, "#c39f6f"), (0.33, "#d9ba8c"), (0.67, "#e6cfa8"), (1.0, "#eedfc0")]), t.kind.threshold(3.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
pale = fbm(freq=2, octaves=5, gain=0.55, seed=4409).smoothstep(0.35, 0.65) * sun
body = mix(body, mix("#b9a98f", "#d6cab4", line), pale * 0.7)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0006, tile_size=0.6, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.3 + 0.1 * (1 - line) + 0.15 * pale, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
