# String art, 40 cm across: coloured threads stretched between brass pins round circles, their crossings drawing curved envelopes, on a dark felt board
thread = 0.5       # thickness of the thread
@pixel(units=2, out="z pin c sh")
def strings(x, y):
    i, j = floor(x), floor(y)
    k = i % 2 + 2 * (j % 2)
    px, py = x - i - 0.5, y - j - 0.5
    r, a = hypot(px, py), atan2(py, px)
    n = 36
    R = 0.44
    best, cc, pn = 0, 0, 0
    st = 11 + 2 * k
    w = 0.0022 + 0.0024 * thread
    lv = 0
    for g in range(2):
        s = st - 5 * g
        ap = R * cos(3.14159 * s / n)
        if r > ap:
            b = acos(clamp(ap / r, -1, 1))
            for h2 in range(2):
                t = a + b * (1 - 2 * h2)
                q = (t / 6.28319) * n - s * 0.5
                m = round(q)
                an = (m + s * 0.5) / n * 6.28319
                d = abs(px * cos(an) + py * sin(an) - ap)
                along = -px * sin(an) + py * cos(an)
                if d < w and r < R:
                    z = 0.45 + 0.12 * g + 0.08 * h2 + 0.1 * sqrt(1 - (d / w) ** 2)
                    if z > best:
                        best, cc = z, 1 + g + 2 * ((k + 0) % 2)
                lv = max(lv, smoothstep(d, w * 3, w) * (r < R))
    f = a / 6.28319 * n
    d = hypot((f - round(f)) * 6.28319 / n * r, r - R)
    if d < 0.0085:
        return 0.7 + 0.3 * sqrt(1 - (d / 0.0085) ** 2), 1, 0, 0
    return best, 0, cc, lv
s    = strings()
felt = scratches(count=5000, length=(0.008, 0.03), width=0.0009, angle_spread=360, curve=1, seed=2191)
soft = fbm(freq=5, octaves=5, seed=2193)
bd   = mix("#262a3c", "#3c425a", 0.4 * soft + 0.6 * felt) * (1 - 0.35 * s.sh)
hue  = ramp(s.c / 4, [(0, "#f0b43c"), (0.4, "#38b8b0"), (0.65, "#e8566c"), (0.9, "#ece6d8")], interpolation="constant")
on   = s.z.smoothstep(0.1, 0.2)
material(relief=0.014, tile_size=0.4, base=surface(albedo=mix(mix(bd, hue, on), "#d8b060", s.pin), roughness=mix(mix(0.92, 0.55, on), 0.24, s.pin), height=max(s.z, 0.12 * felt), metallic=s.pin))
