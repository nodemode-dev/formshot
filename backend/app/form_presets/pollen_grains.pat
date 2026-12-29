# Pollen under the microscope, 1 mm across: giant heap of pollen in false colour: spiked balls, netted balls, three-slit beans and smooth grains with pores
spikes = 0.6       # length of the spikes
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=5, out="h id vein kind")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_kind = 0
    ty = 0
    for lay in range(3):
        s = 6041 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.42 + 0.36 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        ty = floor(rnd(a, b, s + 10) * 4)
                        ds = sqrt(max(1 - q * q, 0))
                        al = asin(min(q, 0.999))
                        e, w = 1 - q, 0
                        zz = 0.8 * ds
                        if ty < 1:
                            f1 = log(max(tan(al / 2), 0.0005))
                            p1, p2 = (13 * th + 8 * f1) / 6.2832, (8 * th - 13 * f1) / 6.2832
                            rr = hypot(p1 - floor(p1) - 0.5, p2 - floor(p2) - 0.5)
                            w = smoothstep(rr, 0.42, 0.05)
                            qq = q / 0.86
                            e = 1 - qq if qq < 1 else 0
                            zz = 0.7 * sqrt(max(1 - qq * qq, 0)) + 0.3 * spikes * w
                            if qq >= 1 and abs(sin(th * 9)) > 0.72 + 1.6 * (q - 0.86) / max(spikes, 0.05):
                                e, w, zz = 0.02, 1, 0.08
                        elif ty < 2:
                            d1, w1 = cells(x + 0.37 * lay, y + 0.61 * lay, 0.27, 6050)
                            w = smoothstep(d1, 0.045, 0.02)
                            zz = 0.76 * ds + 0.09 * w
                        elif ty < 3:
                            t3 = th - 2.0944 * round(th / 2.0944)
                            sl = smoothstep(abs(q * sin(t3)), 0.13 * (1.1 - 0.3 * q), 0.03) * smoothstep(q, 0.16, 0.3) * (1 if cos(t3) > 0 else 0)
                            zz = 0.8 * ds - 0.26 * sl + 0.02 * abs(sin(24 * u) * sin(24 * v))
                            w = -sl
                        else:
                            pr = hypot(u - 0.2, v + 0.15)
                            pr2 = hypot(u + 0.42, v - 0.4)
                            ri = max(smoothstep(abs(pr - 0.15), 0.06, 0.02), smoothstep(abs(pr2 - 0.12), 0.05, 0.02))
                            zz = 0.8 * ds + 0.07 * ri - 0.1 * smoothstep(min(pr, pr2 + 0.03), 0.12, 0.08)
                            w = 0.6 * ri
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_kind = ty
    return best, me, ve, q_kind
f    = foliage()
r    = tile_random(f.id, seed=6071).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=6073)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=6074)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix(mix("#d08a2a", "#e3b24a", r), mix("#a8a04a", "#c9c47a", r), f.kind.smoothstep(0.5, 0.6)), mix("#c26a4a", "#d99a78", r), f.kind.smoothstep(1.5, 1.6)), mix("#7f9aa8", "#aebfc4", r), f.kind.smoothstep(2.5, 2.6)) * (1 - 0.5 * (0 - f.vein).clamp())
col  = mix(col, "#f0e6c0", f.vein.clamp() * 0.45) * (0.3 + 0.75 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2a2a30", "#45434a", g), col, on), roughness=mix(0.92, 0.6, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.15 * (0.5 + depth), tile_size=0.001, base=base)
