# Plasticine landscape, 40 cm across: rolled lumps of modelling clay pressed over each other in greens and brown, fingerprints and tool marks
@pixel(units=5, out="height id s1 s2")
def lumps(x, y):
    best, me, o_s1, o_s2 = 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a0, b0 = i % 5, j % 5
            for k in range(1):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 741 + q)), y - j - (0 + 1 * rnd(a0, b0, 742 + q))
                an = 6.2832 * rnd(a0, b0, 743 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 744 + q)
                sz = 0.62 + 0.3 * lf
                sx = sz * (1 + 0.5 * rnd(a0, b0, 744 + q))
                dd = hypot(u / sx, v / sz) + 0.06 * noise(x, y, 0.4, 0.4, 745)
                e = 1 - dd
                hh = 0.15 + 0.5 * rnd(a0, b0, 746 + q) + 0.28 * (1 - dd ** 4)
                s1, s2 = u, v
                if e > 0 and hh > best:
                    best, me, o_s1, o_s2 = hh, 1 + a0 + 5 * b0 + 25 * k, s1, s2
    return best, me, o_s1, o_s2
prints = 0.6       # depth of the fingerprints
s    = lumps()
r    = tile_random(s.id, seed=747).value
@pixel(units=5, out="p at")
def fingers(x, y):
    best, on = 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x * 1.2) + m - 1, floor(y * 1.2) + n - 1
            a, b = i % 6, j % 6
            px, py = x * 1.2 - i - rnd(a, b, 751), y * 1.2 - j - rnd(a, b, 752)
            an = 6.2832 * rnd(a, b, 753)
            u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            z = 1 - hypot(u / 0.42, v / 0.3)
            if z > on:
                on = z
                q = (hypot(u * 0.8 + 0.12, v) + 0.03 * noise(x, y, 0.4, 0.4, 754)) * 26
                best = 0.5 + 0.5 * sin(q * 6.2832 * 0.8)
    return best, on
f    = fingers()
pm   = f.at.smoothstep(0, 0.25) * prints
fine = fbm(freq=30, octaves=5, gain=0.65, seed=755)
smear = warp(fbm(freq=8, octaves=3, seed=756), amount=0.05, freq=5, seed=757)
hue  = ramp(r, [(0, "#4f9a4a"), (0.25, "#86bc4c"), (0.5, "#8a5f3c"), (0.7, "#3f7c58"), (0.88, "#d8b04a")], interpolation="constant")
col  = mix(hue * 0.86, hue * 1.12, smear.smoothstep(0.35, 0.65)) * (0.94 + 0.1 * fine) * (1 - 0.14 * pm * (1 - f.p))
material(relief=0.09, tile_size=0.4, base=surface(albedo=mix("#3a2c26", col, s.height.smoothstep(0.02, 0.1)), roughness=0.5 + 0.12 * fine - 0.08 * pm * f.p, height=s.height - 0.035 * pm * (1 - f.p) - 0.02 * f.at.smoothstep(0, 0.6) * prints + 0.03 * smear))
