# Lotus seed pods, 30 cm across: flat-topped green and brown pods like shower heads, a seed sitting in every round hole
dry = 0.5          # from green to brown
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein hole seed2")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_hole = 0
    q_seed2 = 0
    ho, sd = 0, 0
    for lay in range(2):
        s = 5801 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.5 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.5 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.72 + 0.24 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        rr = q / 0.95 + 0.02 * sin(9 * th + 6 * rnd(a, b, s + 6))
                        e = 1 - rr
                        ho, sd = 0, 0
                        n1 = 1
                        for k in range(3):
                            rk = 0.3 * k + 0.02 * k
                            nk = 1 if k < 1 else 6 * k
                            t1 = th * nk / 6.2832 + 0.3 * k + 0.2 * rnd(a, b, s + 7)
                            ta = (t1 - round(t1)) * 6.2832 / nk
                            px1, py1 = q * cos(ta) - rk, q * sin(ta)
                            h1 = hypot(px1, py1) if k > 0 else q
                            ho = max(ho, smoothstep(h1, 0.125, 0.105))
                            sd = max(sd, sqrt(max(1 - (h1 / 0.088) ** 2, 0)))
                        w = smoothstep(rr, 0.9, 0.98)
                        zz = 0.4 * smoothstep(rr, 1.0, 0.86) + 0.05 * rr * rr - 0.14 * ho + 0.15 * sd + 0.02 * cos(18 * th) * smoothstep(rr, 0.75, 1)
                        if e > 0:
                            z = 0.1 + 0.26 * lay + 0.7 * 0.26 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_hole = ho
                                q_seed2 = sd
    return best, me, ve, q_hole, q_seed2
wr1  = warp(worley(scale=40, bend=0.5, seed=5815).border, amount=0.01, freq=10, seed=5816).smoothstep(0, 0.35)
f    = foliage()
r, s = tile_random(f.id, seed=5821).value, tile_random(f.id, seed=5822).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5823)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5824)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix("#7f9a48", "#a9bc6c", r), mix("#7a5a38", "#a98458", s), (dry * 1.4 - 0.2 + 0.7 * (r - 0.5)).smoothstep(0.35, 0.65)) * (0.75 + 0.3 * wr1), mix("#3a2a1a", mix("#6f7a3c", "#4a3626", dry), f.seed2.smoothstep(0, 0.3)), f.hole)
col  = mix(col, "#d3c68c", f.vein * 0.4) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#17190f", "#30331d", g), col, on), roughness=mix(0.92, 0.62 - 0.25 * f.seed2, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.1 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
