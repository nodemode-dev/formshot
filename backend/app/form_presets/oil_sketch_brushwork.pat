# Oil sketch, 50 cm across: loose thin brushwork over a warm toned ground, slanting strokes of sage, grey blue and cream that leave the ground showing
@pixel(units=8, out="height id hr zn et")
def lay(x, y):
    best, me, o_hr, o_zn, o_et = 0, 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a0, b0 = i % 8, j % 8
            for k in range(1):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1781 + q)), y - j - (0 + 1 * rnd(a0, b0, 1782 + q))
                an = -0.9 + 0.8 * noise(a0 + 0.5, b0 + 0.5, 4, 4, 1790) + 0.5 * (rnd(a0, b0, 1783 + q) - 0.5)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1784 + q)
                s1, s2 = 1.0 + 0.5 * lf, 0.26 + 0.14 * rnd(a0, b0, 1784 + q)
                hr = noise(v + 0.37 * a0, u * 0.05 + 0.71 * b0, 0.05, 0.3, 1785) + 0.6 * noise(v + 0.13 * b0, u * 0.08 + 0.7 * a0, 0.02, 0.4, 1786)
                e = min(s1 - abs(u) + 0.3 * hr, s2 - abs(v) + 0.03 * hr) * (rnd(a0, b0, 1787 + q) > 0.22)
                hh = 0.15 + 0.7 * rnd(a0, b0, 1788 + q) + 0.04 * hr
                zn = 0.5 + 0.8 * noise(i + 0.5, j + 0.5, 3.4, 2.6, 1789)
                et = min(s1 - abs(u), 3 * (s2 - abs(v)))
                if e > 0 and hh > best:
                    best, me, o_hr, o_zn, o_et = hh, 1 + a0 + 8 * b0 + 64 * k, hr, zn, et
    return best, me, o_hr, o_zn, o_et
body = 0.4         # how opaque the paint is
s    = lay()
r    = tile_random(s.id, seed=1791).value
wv   = weave(count=110, seed=1792)
fine = fbm(freq=50, octaves=4, gain=0.7, seed=1793)
gnd  = mix("#a8683e", "#c08654", 0.5 * fbm(freq=4, octaves=6, seed=1794) + 0.5 * wv.height)
hue  = ramp((s.zn + 0.35 * (r - 0.5)).clamp(), [(0, "#4a5a5c"), (0.25, "#7f8f78"), (0.45, "#a4aa86"), (0.6, "#d8c8a0"), (0.78, "#9ab0ba"), (1, "#e8e0cc")])
cov  = s.height.smoothstep(0.02, 0.05) * (0.5 + 0.7 * body + 0.35 * s.hr - 0.35 * (wv.height - 0.5)).clamp()
material(relief=0.005, tile_size=0.5, base=surface(albedo=mix(gnd, hue * (0.9 + 0.2 * fine), cov), roughness=0.5 + 0.2 * fine - 0.1 * cov, height=0.2 * wv.height + 0.3 * cov * (0.5 + 0.35 * s.hr + 0.5 * s.height)))
