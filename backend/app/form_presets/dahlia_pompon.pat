# Pompon dahlia, 15 cm across: perfect balls of quilled petals, every petal a little rolled cup, set in crossing spirals
red = 0.5          # from apricot to burgundy
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=2, out="h id vein cup n far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_cup = 0
    q_n = 0
    q_far = 0
    for lay in range(1):
        s = 3441 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 8) % 2, (j + 8) % 2
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.35 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.35 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.86 + 0.24 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        f1 = log(max(tan(asin(min(q, 0.999)) / 2), 0.0005))
                        p1, p2 = (13 * th + 8 * f1) / 6.2832, (8 * th - 13 * f1) / 6.2832
                        c1, c2 = floor(p1), floor(p2)
                        a1, a2 = p1 - c1 - 0.5, p2 - c2 - 0.5
                        o, s1 = (8 * a1 - 13 * a2) / 15.2643, (13 * a1 + 8 * a2) / 15.2643
                        nn = c1 * 8 - c2 * 13 + 2000
                        rr = hypot(s1, (o - 0.05) * 0.9)
                        cup = smoothstep(rr, 0.5, 0.36)
                        e = 1 - q
                        dome0 = sqrt(max(1 - q * q, 0))
                        w = smoothstep(hypot(s1 * 1.15, o + 0.12), 0.3, 0.12)
                        zz = 0.75 * dome0 + 0.17 * cup - 0.2 * w + 0.12 * o * cup
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 2 * b + 4 * lay, w
                                q_cup = cup
                                q_n = rnd(nn, a + 3 * b, 3450)
                                q_far = q
    return best, me, ve, q_cup, q_n, q_far
f    = foliage()
r    = tile_random(f.id, seed=3461).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3463)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3464)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp((0.45 * r + 0.9 * red - 0.2 + 0.18 * (f.n - 0.5)).clamp(), [(0, "#e3a45a"), (0.3, "#dc6a45"), (0.6, "#c2304a"), (1, "#6f1a3a")]) * (0.35 + 0.75 * f.cup)
col  = mix(col, "#4a0f22", f.vein * 0.55) * (0.45 + 0.6 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f3018", "#3c5a2a", g), col, on), roughness=mix(0.92, 0.55 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.17 * (0.5 + depth), tile_size=0.15, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
