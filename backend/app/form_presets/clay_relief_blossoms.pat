# Clay relief, 40 cm across: big overlapping petals and curling stems modelled by hand in red clay, finger strokes, tool lines and slip in the corners
@pixel(units=3, out="height id ds")
def petals(x, y):
    best, me, o_ds = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 3, j % 3
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2311 + q)), y - j - (0 + 1 * rnd(a0, b0, 2312 + q))
                an = 6.2832 * rnd(a0, b0, 2313 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2314 + q)
                n_ = 5 + floor(3 * rnd(a0, b0, 2314 + q))
                sz = 0.62 + 0.2 * lf
                rr, aa = hypot(u, v) / sz, atan2(v, u)
                hh, e, ds = 0, -1, 0
                z_ = 0.2 + 0.25 * rnd(a0, b0, 2315 + q)
                for w in range(5):
                    if w < 3:
                        pp = aa * n_ / 6.2832 + 0.37 * w
                        c = floor(pp)
                        f = (pp - c - 0.5) * 2
                        s_ = 1 - 0.27 * w
                        ro = s_ * (0.72 + 0.28 * sqrt(max(1 - f * f, 0))) * (1 + 0.05 * noise(x, y, 0.3, 0.3, 2316))
                        if rr < ro:
                            g = z_ + 0.13 * w + 0.2 * (rr / ro) ** 2 * (1 - 0.6 * f * f) + 0.05 * f - 0.09 * smoothstep(ro - rr, 0.05, 0.0)
                            ln = f * 5 + 0.4 * noise(x, y, 0.4, 0.4, 2317)
                            g -= 0.025 * smoothstep(abs(ln - floor(ln) - 0.5), 0.16, 0.05) * smoothstep(rr / ro, 0.95, 0.7)
                            if g > hh:
                                hh, e, ds = g, 1, rr / ro
                if rr < 0.2:
                    a_, b_ = u * 22, v * 22
                    g = z_ + 0.42 + 0.1 * sqrt(1 - (rr / 0.2) ** 2) + 0.05 * smoothstep(hypot(a_ - floor(a_) - 0.5, b_ - floor(b_) - 0.5), 0.45, 0.1)
                    if g > hh:
                        hh, e = g, 1
                if e > 0 and hh > best:
                    best, me, o_ds = hh, 1 + a0 + 3 * b0 + 9 * k, ds
    return best, me, o_ds
wetn = 0.35        # sheen of damp clay
s    = petals()
d    = fine_detail(size=0.02, specks=0.3, pits=0.35, cracks=0.15, seed=2318)
fing = warp(aniso_noise(scale=(50, 9), octaves=3, gain=0.55, seed=2319), amount=0.06, freq=4, octaves=2, seed=2320)
bgw  = warp(waves(shape="sine", freq=(6, 9)), amount=0.12, freq=3, octaves=2, seed=2321)
on   = s.height.smoothstep(0.02, 0.1)
hh   = mix(0.1 + 0.08 * bgw, s.height, on)
low  = (1 - cavity(hh, radius=0.015, strength=5)).clamp()
clay = mix("#a65a3c", "#c47a54", 0.6 * d.tone + 0.5 * (fing - 0.25))
material(relief=.09, tile_size=0.4, base=surface(albedo=mix(mix(clay, "#d89a74", hh.smoothstep(0.55, 0.9) * 0.4), "#6a3424", low * 0.7), roughness=0.78 - 0.35 * wetn + 0.12 * d.tone, height=hh + 0.025 * fing + 0.02 * d.height))
