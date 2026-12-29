# Stone marbling, 25 cm across: drops of ink dropped on ink that squeezed each other into rounded islands with thin veins, slate, wine, sand and white
@pixel(units=6, out="height id rg ky")
def drop(x, y):
    best, me, o_rg, o_ky = 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 6, j % 6
            for k in range(4):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2131 + q)), y - j - (0 + 1 * rnd(a0, b0, 2132 + q))
                an = 6.2832 * rnd(a0, b0, 2133 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2134 + q)
                sz = (0.2 + 0.5 * lf ** 2) * (1.15 - 0.22 * k)
                rr = hypot(px, py) * (1 + 0.1 * noise(x, y, 0.8, 0.8, 2134 + q))
                e = sz - rr
                hh = 0.05 + 0.2 * k + 0.15 * rnd(a0, b0, 2135 + q)
                rg = rr / sz
                ky = k
                if e > 0 and hh > best:
                    best, me, o_rg, o_ky = hh, 1 + a0 + 6 * b0 + 36 * k, rg, ky
    return best, me, o_rg, o_ky
veins = 0.5        # width of the pale veins
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=2136) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=2137) - 0.5)
s    = drop()
r    = warp(tile_random(s.id, seed=2138).value, by=flow, amount=0.06)
rg   = warp(s.rg, by=flow, amount=0.06)
hh   = warp(s.height, by=flow, amount=0.06)
fine = fbm(freq=110, octaves=4, gain=0.9, seed=2139)
col  = ramp(r, [(0, "#4a5a68"), (0.24, "#7a2a34"), (0.44, "#c8a878"), (0.62, "#24262c"), (0.78, "#8a9ca4"), (0.92, "#d8885a")], interpolation="constant")
ed   = (rg - 0.95 + 0.2 * veins).smoothstep(0, 0.03)
rin  = (0.03 - abs(rg - 0.6)).smoothstep(0, 0.02) * (r * 7).fract().smoothstep(0.5, 0.52)
col  = mix(mix("#7a2a34", col, hh.smoothstep(0.01, 0.04)), "#ece4d2", max(ed, rin) * hh.smoothstep(0.01, 0.04))
material(relief=0.0005, tile_size=0.25, base=surface(albedo=col * (0.86 + 0.22 * fine), roughness=0.46 + 0.14 * fine, height=0.5 + 0.35 * fine))
