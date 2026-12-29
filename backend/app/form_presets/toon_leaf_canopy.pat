# Toon leaves, 1 m across: broad pointed leaves lying over each other in four flat greens, bold midribs, light on one half
@pixel(units=6, out="height id s1 t1")
def leafs(x, y):
    best, me, o_s1, o_t1 = 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a0, b0 = i % 6, j % 6
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 371 + q)), y - j - (0 + 1 * rnd(a0, b0, 372 + q))
                an = 6.2832 * rnd(a0, b0, 373 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 374 + q)
                sz = 0.62 + 0.3 * lf
                w_ = 0.42 * sz * (1 - (u / sz) ** 2) * (1 - 0.35 * u / sz)
                e = min(w_ - abs(v), sz - abs(u))
                z = rnd(a0, b0, 375 + q)
                hh = 0.25 + 0.55 * z + 0.12 * smoothstep(e, 0, 0.1) - 0.06 * smoothstep(abs(v), 0.05, 0.0)
                s1 = v / max(w_, 0.05)
                t1 = u / sz
                if e > 0 and hh > best:
                    best, me, o_s1, o_t1 = hh, 1 + a0 + 6 * b0 + 36 * k, s1, t1
    return best, me, o_s1, o_t1
gloss = 0.4        # waxiness
s    = leafs()
r    = tile_random(s.id, seed=376).value
brush = warp(fbm(freq=9, octaves=3, gain=0.45, seed=377), amount=0.03, freq=7, seed=378)
rib  = (0.09 - abs(s.s1)).smoothstep(0, 0.04)
vein = (0.12 - abs((abs(s.s1) * 0.9 - s.t1 * 3).fract() - 0.5)).smoothstep(0, 0.05) * abs(s.s1).smoothstep(0.1, 0.2)
col  = ramp(r, [(0, "#3f8c46"), (0.3, "#57a94c"), (0.55, "#2f7550"), (0.8, "#86c456")], interpolation="constant")
col  = mix(col * 0.78, col * 1.12, s.s1.smoothstep(-0.02, 0.02))
col  = mix(mix(col, col * 0.7, vein * 0.7), "#cfe88c", rib * 0.8)
col  = mix(col, "#24523c", abs(s.s1).smoothstep(0.88, 0.96) * 0.6)
material(relief=0.05, tile_size=1.0, base=surface(albedo=mix("#1f3d30", col, s.height.smoothstep(0.02, 0.1)), roughness=0.75 - 0.35 * gloss + 0.1 * brush, height=s.height - 0.03 * vein))
