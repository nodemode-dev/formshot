# Treasure floor, 60 cm across: faceted gems, pearls and gold rings strewn over a bed of coins, ruby, emerald, sapphire and topaz
@pixel(units=6, out="height id ty sh wh")
def gems(x, y):
    best, me, o_ty, o_sh, o_wh = 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 6, j % 6
            for k in range(1):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 881 + q)), y - j - (0 + 1 * rnd(a0, b0, 882 + q))
                an = 6.2832 * rnd(a0, b0, 883 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 884 + q)
                kd = rnd(a0, b0, 884 + q)
                n_ = 6 + 2 * floor(2.9 * rnd(a0, b0, 885 + q))
                sz = 0.2 + 0.2 * lf
                rr, aa = hypot(u, v * (1 + 0.35 * (kd > 0.5))), atan2(v, u) / 6.2832
                f = aa * n_ - floor(aa * n_) - 0.5
                d = rr * cos(f * 6.2832 / n_)
                z = 0.25 + 0.4 * rnd(a0, b0, 886 + q)
                ty = 1
                sh = 0
                if kd > 0.84:
                    sz *= 0.75
                    e = sz - rr
                    hh = z + 0.8 * sqrt(max(sz * sz - rr * rr, 0))
                    ty = 3
                elif kd > 0.68:
                    e = 0.075 - abs(rr - sz)
                    hh = z + sqrt(max(0.005625 - (rr - sz) ** 2, 0)) * 1.6
                    ty = 2
                else:
                    e = sz * 0.95 - d
                    fl = floor(aa * n_)
                    tb = sz * 0.5
                    hh = z + 0.6 * min(sz * 0.95 - d, 0.42 * sz)
                    sh = 0.5 + 0.5 * cos((fl + 0.5) * 6.2832 / n_ + an + 2.2) * (d > tb)
                    if d < tb:
                        sh = 0.75
                wh = rnd(a0, b0, 887 + q)
                if e > 0 and hh > best:
                    best, me, o_ty, o_sh, o_wh = hh, 1 + a0 + 6 * b0 + 36 * k, ty, sh, wh
    return best, me, o_ty, o_sh, o_wh
light = 0.5        # fire in the stones
s    = gems()
on   = s.height.smoothstep(0.05, 0.1)
c    = scatter(count=700, size=0.042, scale=(0.75, 1), profile="flat", softness=0.12, value=(0.1, 1), rough=0.08, seed=888)
c2   = scatter(count=700, size=0.03, scale=(0.75, 1), profile="flat", softness=0.2, value=(0.1, 1), rough=0.08, seed=888)
fine = fbm(freq=50, octaves=5, gain=0.7, seed=889)
g    = ((s.ty - 1.5).smoothstep(0, 0.01) * (2.5 - s.ty).smoothstep(0, 0.01)) * on
pe   = (s.ty - 2.5).smoothstep(0, 0.01) * on
gem  = ramp(s.wh, [(0, "#c0203c"), (0.25, "#1f9a5c"), (0.5, "#2f5fc8"), (0.72, "#e8a030"), (0.88, "#9a4fc0")], interpolation="constant") * (0.45 + 0.95 * s.sh)
gold = mix("#d8a544", "#f3d488", 0.5 * fine + 0.5 * tile_random(c.id, seed=890).value)
stone = on * (1 - g) * (1 - pe)
material(relief=0.06, tile_size=0.6, base=surface(albedo=mix(mix(gold, mix("#e2dcd2", "#efe9e4", fine), pe), gem, stone), roughness=mix(0.26 + 0.18 * fine, 0.07, max(stone, pe)), height=mix(0.2 * c.height + 0.05 * c2.height, 0.2 + s.height, on), metallic=1 - max(stone, pe).threshold(0.5), emissive=gem * stone * light * 0.7))
