# Wax crayon, 30 cm across: zigzag scribbles in red, yellow, blue and green rubbed over white paper, waxy build-up and speckled gaps, crumbs of wax
@pixel(units=3, out="height id wx")
def scrib(x, y):
    best, me, o_wx = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 3, j % 3
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1811 + q)), y - j - (0 + 1 * rnd(a0, b0, 1812 + q))
                an = 0.5 + 1.0 * (rnd(a0, b0, 1813 + q) - 0.5) + 1.57 * (rnd(a0, b0, 1813 + q + 5) > 0.6)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1814 + q)
                s1, s2 = 0.75 + 0.3 * lf, 0.42 + 0.2 * rnd(a0, b0, 1814 + q)
                f = 6 + 3 * rnd(a0, b0, 1815 + q)
                w_ = 0.03 * noise(x, y, 0.5, 0.5, 1816 + q)
                t = (u + w_) * f + 0.35 * v / s2
                z_ = abs(t - floor(t) - 0.5) * 2
                en = s2 * (0.75 + 0.35 * rnd(floor(t) + 50, a0 + 3 * b0, 1817 + q))
                d = abs(z_ - 0.5 * (v / en + 1))
                e = 0.3 - d - 3 * max(abs(v) - en, 0) - 9 * max(abs(u) - s1, 0)
                hh = 0.2 + 0.25 * k + 0.1 * rnd(a0, b0, 1818 + q) + 0.0 * e
                wx = clamp(e / 0.24, 0, 1)
                if e > 0 and hh > best:
                    best, me, o_wx = hh, 1 + a0 + 3 * b0 + 9 * k, wx
    return best, me, o_wx
press = 0.55       # pressure of the hand
s    = scrib()
r    = tile_random(s.id, seed=1819).value
tooth = fbm(freq=56, octaves=4, gain=0.8, seed=1820)
crumb = scatter(count=900, size=0.003, scale=(0.3, 1), rough=1, seed=1821).height
on   = (s.wx.pow(0.5) * (0.55 + 0.7 * press) + 1.1 * (tooth - 0.5) - 0.38).smoothstep(0, 0.12) * s.height.smoothstep(0.02, 0.04)
hue  = ramp(r, [(0, "#d23a34"), (0.2, "#eebc2c"), (0.4, "#2f62b8"), (0.6, "#3f9a50"), (0.78, "#e87a2c"), (0.9, "#8a4aa0")], interpolation="constant")
paper = mix("#e6e2d8", "#f0ede4", tooth)
material(relief=0.003, tile_size=0.3, base=surface(albedo=mix(paper, hue * (0.86 + 0.25 * s.wx) , on * 0.94), roughness=mix(0.88, 0.42, on), height=0.5 * tooth + 0.25 * on + 0.1 * crumb * on))
