# Sweet chestnuts in their burrs, 30 cm across: green hedgehog husks split open on shiny brown chestnuts, spines in every direction
split = 0.55       # how many have burst
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein nut far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_nut = 0
    q_far = 0
    nut = 0
    for lay in range(2):
        s = 5771 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 0.75:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.56 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        rr = q / 0.9
                        sl = 1 if rnd(a, b, s + 10) < split else 0
                        gap = 0.62 * sl - q * (0.78 + 0.5 * abs(cos(2 * th)) ** 0.7)
                        n3 = th - 2.0944 * round(th / 2.0944)
                        nut = 0
                        a5 = noise(u * 4 + 9 * rnd(a, b, s + 6), v * 4, 0.3, 0.3, 5775)
                        e = 0.97 - rr + 0.05 * a5
                        sp = th * 14 + 7 * a5 + 5 * sin(q * 7)
                        rd = q * 9 + 2 * a5
                        w = smoothstep(min(abs(sin(sp)), abs(sin(sp * 0.6 + rd * 1.3))), 0.34, 0.04)
                        zz = 0.75 * sqrt(max(1 - rr * rr, 0)) + 0.14 * w
                        if gap > 0:
                            nut = 1
                            e, w = 0.2, 0
                            cg = q * abs(sin(1.5 * th))
                            zz = 0.36 + 0.26 * smoothstep(cg, 0.0, 0.2) - 0.35 * q * q
                            w = smoothstep(cg, 0.05, 0.01) * 0 
                        elif sl > 0 and gap > -0.1:
                            nut, w = 2, 0
                            zz = zz * 0.95 + 0.04
                        if e > 0:
                            z = 0.1 + 0.3 * lay + 0.7 * 0.3 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_nut = nut
                                q_far = q
    return best, me, ve, q_nut, q_far
sp   = scatter(count=2600, shape="line", size=0.036, scale=(0.5, 1), aspect=0.055, value=(0.4, 1), rough=0.2, seed=5785)
f    = foliage()
r, s = tile_random(f.id, seed=5791).value, tile_random(f.id, seed=5792).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5793)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5794)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix("#6f8a35", "#a3b558", r), "#b59a55", s.smoothstep(0.6, 0.9) * 0.7), mix(mix("#5a2a14", "#8a4422", s), "#ddd2ae", (f.nut - 1).clamp()), f.nut.clamp()) * (1.1 - 0.75 * f.far * f.far)
col  = mix(col, "#d3d592", f.vein * 0.5) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
burr = (1 - f.nut.clamp()) * on
col  = mix(col, mix("#a9b860", "#dfdca6", tile_random(sp.id, seed=5786).value), sp.height.smoothstep(0.15, 0.45) * burr)
base = surface(albedo=mix(mix("#2a2015", "#523d26", g), col, on), roughness=mix(0.92, mix(0.7, 0.2, f.nut.clamp() * (2 - f.nut).clamp()), on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.2 * sp.height * burr, on))
material(relief=0.13 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
