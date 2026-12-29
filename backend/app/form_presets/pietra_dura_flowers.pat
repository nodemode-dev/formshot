# Pietra dura flowers, 60 cm across: black marble inlaid with blossoms of agate, coral and lapis on curling jade stems, every petal its own shaded stone

shade = 0.6        # light and dark within the petals
@pixel(units=4, out="kind tone id edge")
def bloom(x, y):
    kind, tone, who, ed = 0, 0, 0, 1
    i0, j0 = floor(x), floor(y)
    for q in range(2):
        s, t = (x, y) if q == 0 else (y, x)
        w = t - (2 * round((t - 0.5) / 2) + 0.5) - 0.3 * sin(3.1416 * s)
        g = abs(w)
        if g < 0.028:
            kind, tone, who, ed = 1, 0.5 + 12 * w, 900 + q, smoothstep(0.028 - g, 0, 0.008)
        lf = s * 3
        n = floor(lf)
        for z in (0, 1):
            fx = (lf - n - 0.5) / 3
            sg = 1 if (n + z) % 2 == 0 else -1
            if z == 0:
                a = 0.75 * sg
                ux, uy = fx * cos(a) + (w - 0.12 * sg) * sin(a), (w - 0.12 * sg) * cos(a) - fx * sin(a)
                lw = 0.052 * max(1 - (ux / 0.125) ** 2, 0)
                if abs(uy) < lw:
                    kind, tone, who, ed = 1, 0.5 + uy * 7, 1000 + (n + 24) % 12 + 40 * q + 100 * ((floor(t / 2) + 4) % 2), smoothstep(lw - abs(uy), 0, 0.01)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            px, py = x - i - 0.5, y - j - 0.5
            big = ((u + v) % 2) == 0
            R = 0.4 if big else 0.2
            pn = 5 + floor(4 * rnd(u, v, 1541)) if big else 5
            r, th = hypot(px, py), atan2(py, px) + 6 * rnd(u, v, 1542)
            for z in range(2):
                a = th * pn / 6.2832 + 0.5 * z
                f = a - floor(a) - 0.5
                RR = R * (1 - 0.38 * z)
                lim = RR * (1 - 0.55 * abs(2 * f) ** 2.6) * (1 - 0.1 * exp(-(f * 16) ** 2))
                if r < lim:
                    kind, tone = 2 + (floor(rnd(u, v, 1543) * 3) + z) % 3, r / RR * 0.8 + 0.6 * f
                    who, ed = 1 + (floor(a) + 20) % 10 + 12 * (u + 4 * v) + 300 * z, min(smoothstep(lim - r, 0, 0.012), smoothstep(0.5 - abs(f), 0, 0.03 / max(r * 8, 0.3)))
            if r < R * 0.2:
                kind, tone, who, ed = 5, 1 - r / (R * 0.2), 700 + u + 4 * v, smoothstep(R * 0.2 - r, 0, 0.01)
    return kind, tone, who, ed
b = bloom()
cloud = fbm(freq=11, octaves=7, gain=0.64, seed=1554)
own = tile_random(b.id, seed=1556).value
d = fine_detail(id=b.id, size=0.02, specks=0.3, pits=0.03, seed=1557)
t = (0.5 + shade * (b.tone - 0.5) + 0.3 * (own - 0.5) + 0.5 * (cloud - 0.5)).clamp()
jade = ramp(t, ["#2c4a34", "#5b8055", "#a3b87c"])
coral = ramp(t, ["#8d2f24", "#cb6a48", "#eebf9b"])
lapis = ramp(t, ["#1d2f6e", "#3f63ae", "#9db6d8"])
agate = ramp(t, ["#a9793f", "#e0c48e", "#f0ead9"])
gold = ramp(t, ["#a86f1f", "#e0a93c", "#f0d488"])
black = mix("#1f1f21", "#2d2d30", cloud)
c1 = mix(black, jade, (b.kind == 1) * 1.0)
c2 = mix(mix(c1, coral, (b.kind == 2) * 1.0), lapis, (b.kind == 3) * 1.0)
stone = mix(mix(c2, agate, (b.kind == 4) * 1.0), gold, (b.kind == 5) * 1.0) * (0.75 + 0.5 * d.tone)
stone = mix(stone, "#201d1a", 0.7 * (1 - b.edge) * (b.kind > 0))
material(relief=0.0005, tile_size=0.6, base=surface(albedo=stone, roughness=0.09 + 0.08 * d.tone + 0.15 * (1 - b.edge), height=0.5 + 0.05 * d.height - 0.2 * (1 - b.edge)))
