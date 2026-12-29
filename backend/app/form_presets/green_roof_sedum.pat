# Sedum roof, 80 cm across: fleshy rosettes in lime, jade and wine red over red grit
red  = 0.3         # wine-red patches
@pixel(units=9, out="height id leaf tip")
def rosettes(x, y):
    best, me, lf, tp = 0, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            u, v = (i + 9) % 9, (j + 9) % 9
            for k in range(2):
                px, py = x - i - rnd(u, v, 1 + 10 * k), y - j - rnd(u, v, 2 + 10 * k)
                sz = 0.32 + 0.42 * rnd(u, v, 3 + 10 * k)
                r = hypot(px, py) / sz
                if r < 1.15:
                    a = atan2(py, px) + 6 * rnd(u, v, 4 + 10 * k)
                    for ring in range(3):
                        cnt = 5 + 2 * ring
                        w = a * cnt / 6.2832 + 0.5 * ring
                        f = w - floor(w) - 0.5
                        reach = 0.42 + 0.31 * ring
                        lw = 0.62 * (1 - (r / reach) ** 3)
                        if r < reach and abs(f) < lw:
                            h = 0.75 - 0.2 * ring + 0.25 * r / reach * 0.6 + 0.2 * (1 - (f / lw) ** 2) + 0.2 * rnd(u, v, 5 + 10 * k) - 0.25 * r
                            if h > best:
                                best, me, lf, tp = h, 1 + u + 9 * v + 81 * k, f, r / reach
    return best, me, lf, tp
s    = rosettes()
r    = tile_random(s.id, seed=6).value
zone = fbm(freq=3, octaves=5, gain=0.55, seed=7)
d    = fine_detail(size=0.02, specks=0.4, pits=0.2, seed=8)
green = ramp(r, [(0, "#5a7a32"), (0.4, "#86a344"), (0.7, "#5f8b63"), (1, "#a9bf6a")])
leaf = mix(green, "#7c2f38", (zone - 0.72 + 0.6 * red + 0.25 * (r - 0.5)).smoothstep(0, 0.1) * 0.85)
leaf = mix(leaf * 0.65, leaf * 1.15, s.tip) * (0.7 + 0.6 * d.tone)
on   = s.height.smoothstep(0.1, 0.3)
grit = mix("#6a3b2a", "#a0694c", fbm(freq=100, octaves=5, gain=0.95, seed=9))
material(relief=0.045, tile_size=0.8, base=surface(albedo=mix(grit, leaf, on), roughness=mix(0.94, 0.42, on), height=max(s.height, 0.12 + 0.08 * d.height)))
