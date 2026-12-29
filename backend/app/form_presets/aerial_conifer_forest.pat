# Conifer forest from above, 60 m across: pointed crowns of dark firs like little stars, clearings with grass and fallen trunks
@pixel(units=11, out="h id lt")
def fir(x, y):
    h, id, lt = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 11, gy % 11
            dx = x - gx - 0.5 - 0.9 * (rnd(a, b, 73) - 0.5)
            dy = y - gy - 0.5 - 0.9 * (rnd(a, b, 74) - 0.5)
            q, w = rnd(a, b, 75), rnd(a, b, 76)
            t = 0.0 + 6.283 * (rnd(a, b, 77) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 11
            s = (0.46 + 0.36 * q) * (0.45 + 0.55 * smoothstep(noise(x, y, 4, 4, 71), -0.45, -0.1))
            th = atan2(v, u) / 6.28318
            n = 9 + floor(5 * w)
            k = th * n
            br = abs(k - floor(k) - 0.5) * 2
            k2 = th * n * 2 + r * 6
            b2 = abs(k2 - floor(k2) - 0.5) * 2
            e = r / (s * (0.7 + 0.3 * (1 - br) + 0.1 * noise(x, y, 0.1, 0.1, 72)))
            if e < 1:
                lay = e * 5 - floor(e * 5)
                z = (1 - e) * (0.8 + 0.6 * q) + 0.1 * (1 - br) + 0.05 * (1 - b2) + 0.07 * lay
                if z > h:
                    h, id, lt = z, me, (1 - br) * 0.6 + 0.4 * lay
    return h, id, lt
open_ = 0.4        # grass showing in the clearings
f    = fir()
r    = tile_random(f.id, seed=81).value
d    = fine_detail(size=0.015, specks=0.5, pits=0.4, seed=82)
soft = fbm(freq=6, octaves=7, gain=0.64, seed=83)
log_ = debris(size=0.05, smallest=0.02, wide=0.04, amount=0.12, small=0.2, split=0, chips=0, bend=0.05, seed=84)
on   = f.h.smoothstep(0.02, 0.06)
gro  = mix("#4d4a34", "#838a4c", (soft - 0.6 + 0.5 * open_).smoothstep(0, 0.2)) * (0.5 + d.tone)
gro  = mix(gro, "#a59b88", log_.cover)
fi   = ramp(r, ["#466a4e", "#56795a", "#6d8a5a", "#3f6258"]) * (0.5 + 0.6 * f.lt + 0.55 * f.h)
fi   = mix(fi, "#8d6f4c", (r - 0.95).smoothstep(0, 0.01) * 0.8)
material(relief=0.06, tile_size=60, base=surface(albedo=mix(gro, fi, on), roughness=0.88, height=mix(0.05 * soft + 0.05 * log_.height, 0.12 + f.h, on)))
