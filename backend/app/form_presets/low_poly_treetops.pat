# Low-poly forest, 20 m across: pine and round trees from above as facetted cones, each with its own green, a few red ones, grass between
@pixel(units=7, out="height id fc ed")
def trees(x, y):
    best, me, o_fc, o_ed = 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 7, j % 7
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 621 + q)), y - j - (0 + 1 * rnd(a0, b0, 622 + q))
                an = 6.2832 * rnd(a0, b0, 623 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 624 + q)
                n_ = 6 + 2 * floor(2 * rnd(a0, b0, 624 + q))
                sz = 0.34 + 0.24 * lf
                rr, aa = hypot(u, v), atan2(v, u) / 6.2832
                s = floor(aa * n_)
                f = aa * n_ - s - 0.5
                d = rr * cos(f * 6.2832 / n_) / cos(3.1416 / n_)
                lay = floor(d / sz * 3)
                t = d / sz * 3 - lay
                e = sz - d
                hh = 0.15 + 0.85 * (1 - d / sz * 0.75) * (0.7 + 0.5 * lf) - 0.1 * (1 - t) * (lay > 0)
                fc = 0.5 + 0.5 * cos((s + 0.5) * 6.2832 / n_ + an - 3.9)
                ed = smoothstep(t, 0.75, 0.95) * (e > 0)
                if e > 0 and hh > best:
                    best, me, o_fc, o_ed = hh, 1 + a0 + 7 * b0 + 49 * k, fc, ed
    return best, me, o_fc, o_ed
autumn = 0.25      # share of red and orange trees
s    = trees()
r    = tile_random(s.id, seed=625).value
g    = worley(scale=18, seed=626)
gr   = tile_random(g.id, seed=627).value
hue  = ramp(r, [(0, "#2f7a52"), (0.3, "#3f9650"), (0.55, "#256650"), (0.8, "#6fae48")], interpolation="constant")
hue  = mix(hue, mix("#d8642c", "#e0a030", tile_random(s.id, seed=628).value.threshold(0.5)), (autumn - tile_random(s.id, seed=629).value).smoothstep(0, 0.001))
col  = hue * (0.5 + 0.8 * s.fc) * (1 - 0.25 * s.ed)
land = mix("#8fb85c", "#a8c868", gr)
material(relief=0.09, tile_size=20.0, base=surface(albedo=mix(land * 0.85, col, s.height.smoothstep(0.02, 0.05)), roughness=0.85 - 0.06 * r, height=max(s.height, 0.08 * gr)))
