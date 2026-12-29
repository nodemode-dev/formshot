# Pointillist dots, 30 cm across: thousands of small round touches of pure colour side by side, blue shade drifting into orange and yellow light
@pixel(units=40, out="height id zn")
def touch(x, y):
    best, me, o_zn = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 40, j % 40
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1661 + q)), y - j - (0 + 1 * rnd(a0, b0, 1662 + q))
                an = 6.2832 * rnd(a0, b0, 1663 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1664 + q)
                sz = 0.42 + 0.18 * lf
                rr = hypot(u, v * 1.15) + 0.06 * noise(x, y, 0.4, 0.4, 1664)
                e = sz - rr
                hh = 0.3 + 0.4 * rnd(a0, b0, 1665 + q) + 0.2 * sqrt(max(1 - (rr / sz) ** 2, 0))
                zn = 0.5 + 0.9 * noise(i + 0.5, j + 0.5, 16, 12, 1666) + 0.3 * noise(i + 0.5, j + 0.5, 6, 6, 1667)
                if e > 0 and hh > best:
                    best, me, o_zn = hh, 1 + a0 + 40 * b0 + 1600 * k, zn
    return best, me, o_zn
purity = 0.5       # contrast between neighbours
s    = touch()
r, q = tile_random(s.id, seed=1668).value, tile_random(s.id, seed=1669).value
v    = (s.zn + 0.3 * (r - 0.5)).clamp()
a    = ramp(v, [(0, "#2a3f8c"), (0.22, "#3f78b8"), (0.42, "#5fa88c"), (0.58, "#a8bc58"), (0.74, "#edc040"), (0.9, "#f0dc9a")])
b    = ramp(v, [(0, "#8a4a9c"), (0.22, "#c86a50"), (0.42, "#e08a48"), (0.58, "#d8503a"), (0.74, "#d87a8c"), (0.9, "#8fb8d8")])
col  = mix(a, b, (0.55 * purity - q).smoothstep(0, 0.01))
tooth = weave(count=90, seed=1670)
fine = fbm(freq=80, octaves=3, gain=0.8, seed=1671)
on   = s.height.smoothstep(0.02, 0.06)
material(relief=0.006, tile_size=0.3, base=surface(albedo=mix(mix("#d8ccb4", "#e8dfcc", tooth.height), col * (0.92 + 0.14 * fine), on), roughness=0.42 + 0.16 * fine, height=mix(0.2 * tooth.height, s.height, on)))
