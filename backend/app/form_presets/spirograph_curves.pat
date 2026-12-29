# Gear drawn curves, 30 cm across: looped rosettes drawn with a toothed wheel in red, blue, green and violet ballpoint, dense crossings on squared paper
pen_ = 0.5         # thickness of the line
@pixel(units=2, out="ink c sq")
def loops(x, y):
    ink, cc = 0, 0
    for k in range(2):
        o = 0.5 * k
        i, j = floor(x + o), floor(y + o)
        a, b = i % 2, j % 2
        px, py = x + o - i - 0.5, y + o - j - 0.5
        r, t = hypot(px, py), atan2(py, px)
        s = a + 2 * b + 4 * k
        n = 17 + 4 * floor(4 * rnd(s, 1, 2291))
        R = 0.47 - 0.17 * k
        r0 = R * (0.12 + 0.3 * rnd(s, 2, 2291))
        m = 5 + floor(3 * rnd(s, 3, 2291))
        c_ = (R + r0) / 2
        am = (R - r0) / 2
        if r < R + 0.01 and r > r0 - 0.01:
            z = acos(clamp((r - c_) / am, -1, 1))
            sl = am * sqrt(max(1 - ((r - c_) / am) ** 2, 0.0004)) * n / m
            for g in range(2):
                v = (n * t + (1 - 2 * g) * z * m) / 6.28319
                v2 = v / 1.0
                f = abs(v2 - round(v2)) * 6.28319 * r / n
                d = f / sqrt(1 + (r * m / n / max(am * sqrt(max(1 - ((r - c_) / am) ** 2, 0.0025)), 0.001)) ** 2)
                w = 0.0011 + 0.0016 * pen_
                q = smoothstep(d, w * 1.7, w * 0.6)
                if q > ink:
                    ink, cc = q, s
    u, v = x * 20, y * 20
    sq = max(smoothstep(abs(u - round(u)), 0.05, 0.02), smoothstep(abs(v - round(v)), 0.05, 0.02))
    return ink, cc, sq
s    = loops()
tooth = fbm(freq=80, octaves=4, gain=0.78, seed=2295)
skip = fbm(freq=60, octaves=3, gain=0.8, seed=2296).smoothstep(0.2, 0.4)
hue  = ramp(s.c / 8, [(0, "#c42e36"), (0.09, "#2a4fa8"), (0.21, "#2f8450"), (0.34, "#7a3a96"), (0.46, "#2a4fa8"), (0.59, "#c42e36"), (0.71, "#7a3a96"), (0.84, "#2f8450")], interpolation="constant")
paper = mix(mix("#ebe8de", "#f0eee6", tooth), "#a9c0d0", s.sq * 0.55)
material(relief=.0006, tile_size=0.3, base=surface(albedo=mix(paper, hue, s.ink * (0.75 + 0.25 * skip)), roughness=0.82 - 0.2 * s.ink, height=0.7 * tooth - 0.15 * s.ink))
