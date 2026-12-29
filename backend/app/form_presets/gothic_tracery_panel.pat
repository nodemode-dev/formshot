# Gothic tracery panels, 1 m across: blind windows carved in oak, pointed arches over paired lights and a four-lobed eye
age  = 0.6  # dark wax and dirt in the hollows
wear = 0.35  # where feet have worn it pale
@helper
def arch(u, y, w, foot, spring):
    """distance to a pointed arch, below 0 inside: half width w, from the foot up to where the curve springs"""
    if y > spring:
        return max(abs(u) - w, y - foot)
    return hypot(abs(u) + w, y - spring) - 2 * w

@pixel(units=2, out="height id uv joint")
def lay(x, y):
    i = floor(x)
    u = x - i - 0.5
    d = arch(u, y, 0.4, 1.86, 0.86)
    p = 0.5 - abs(u)
    h, e = 0.9, abs(d)
    if y < 0.09 or y > 1.94:
        return 0.97, 30, (x / 2, y), smoothstep(min(abs(y - 0.09), abs(y - 1.94)), 0.012, 0.003)
    if d < 0:
        h = 0.8 * smoothstep(-d, 0.06, 0.0) + 0.1
        c1 = arch(abs(u) - 0.185, y, 0.155, 1.79, 1.06)
        c2 = hypot(u, y - 0.72) - 0.17
        lobes = 9
        for k in range(4):
            a = 1.5708 * k
            lobes = min(lobes, hypot(u - 0.075 * cos(a), y - 0.72 - 0.075 * sin(a)) - 0.066)
        bar = min(abs(c1), abs(c2))
        h = max(h, 0.75 * smoothstep(bar, 0.04, 0.012))
        if c2 < 0:
            h = max(h, 0.55 * smoothstep(lobes, 0.0, 0.025))
        cusp = min(hypot(abs(abs(u) - 0.185) - 0.155, y - 1.06) - 0.06, hypot(abs(u) - 0.185, y - 0.79) - 0.02)
        if c1 < 0:
            h = max(h, 0.6 * smoothstep(cusp, 0.012, 0.0))
        e = min(e, min(abs(c1) + 0.004, abs(lobes) + 0.004))
    else:
        h = 0.9 - 0.12 * smoothstep(abs(d - 0.045), 0.018, 0.006) - 0.45 * smoothstep(0.075 - min(hypot(u - 0.36, y - 0.23), hypot(u + 0.36, y - 0.23)), 0, 0.03)
    if p < 0.03:
        h = 0.97
    return h, 1 + i, (y / 2, x - i), 0.6 * smoothstep(e, 0.012, 0.002) + smoothstep(p, 0.006, 0.0)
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
    a, b, sk = uv[0] * L, uv[1] * W, 1994 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 1994) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 1994))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 1994))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 1994) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 1994) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 1994) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 1994)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 1994) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 1994), W * (0.1 + 0.8 * rnd(me, 16 + k, 1994)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 1994))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.55 * fine - 0.24 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.36 * fine - 0.5 * pore * 0.6 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=3968).value, tile_random(t.id, seed=6870).value
soft = fbm(freq=5, octaves=8, gain=0.58, seed=6387)
line = w.grain
body = ramp(line, [(0.0, "#7a5230"), (0.33, "#a37344"), (0.67, "#bf925c"), (1.0, "#d2ad79")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=6900)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
rub  = curvature(t.height, radius=0.01).convex * wear
body = mix(body, body * 0.7 + 0.2, rub.clamp() * 0.7)
material(relief=0.035, tile_size=1, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.36 + 0.14 * (1 - line), height=t.height + 0.03 * w.height))
