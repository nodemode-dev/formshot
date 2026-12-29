# Charcoal stick blocks, 40 cm across: side of a charcoal stick dragged in short square blocks, velvety black to pale grey, wiped lights and paper ribs
@pixel(units=6, out="height id tn sk")
def drag(x, y):
    best, me, o_tn, o_sk = 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 6, j % 6
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1871 + q)), y - j - (0 + 1 * rnd(a0, b0, 1872 + q))
                an = 0.7 + 0.5 * (rnd(a0, b0, 1873 + q) - 0.5) + 1.57 * (rnd(a0, b0, 1873 + q + 6) > 0.7)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1874 + q)
                s1, s2 = 0.42 + 0.4 * lf, 0.5 + 0.22 * rnd(a0, b0, 1874 + q)
                e = min(s1 - abs(u), s2 - abs(v)) + 0.03 * noise(x, y, 0.1, 0.1, 1875)
                hh = 0.1 + 0.8 * rnd(a0, b0, 1876 + q)
                tn = 0.3 + 0.7 * rnd(a0, b0, 1877 + q) - 0.35 * smoothstep(u, -s1, s1) + 0.3 * smoothstep(s2 - abs(v), 0.08, 0.0)
                sk = noise(v + 0.31 * a0, u * 0.05 + 0.7 * b0, 0.06, 0.4, 1878)
                if e > 0 and hh > best:
                    best, me, o_tn, o_sk = hh, 1 + a0 + 6 * b0 + 36 * k, tn, sk
    return best, me, o_tn, o_sk
dark = 0.6         # weight of the hand
s    = drag()
laid = waves(shape="sine", freq=(64, 0)) * 0.5 + 0.5 * waves(shape="sine", freq=(0, 5))
tooth = 0.75 * fbm(freq=60, octaves=4, gain=0.8, seed=1879) + 0.12 * laid
z    = fbm(freq=3, octaves=4, seed=1880)
wipe = scratches(count=16, length=(0.12, 0.4), width=0.03, curve=0.6, angle_spread=90, profile="round", seed=1881).smoothstep(0.2, 0.7)
on   = s.height.smoothstep(0.02, 0.05)
v    = ((s.tn * (0.6 + 0.7 * dark) + 0.18 * s.sk) * on + 1.3 * (tooth - 0.5) - 0.12).smoothstep(0, 0.75)
v    = v * (1 - 0.75 * wipe) + 0.16 * z
paper = mix("#ded8ca", "#ece7db", tooth)
material(relief=0.002, tile_size=0.4, base=surface(albedo=mix(paper, "#232324", (v * 1.05).clamp(0, 0.96)), roughness=0.93 - 0.05 * tooth, height=0.7 * tooth + 0.08 * v))
