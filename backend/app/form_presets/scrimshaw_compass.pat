# Scrimshaw on bone, 10 cm across: sailor engraving on polished cow bone: compass rose, rolling waves and a rope border in rubbed-in ink
ink = 0.8          # how much ink has stayed in the cuts
@pixel(units=1, out="cut wash")
def scratch(x, y):
    a, b = x - 0.5, y - 0.5
    d, th = hypot(a, b), atan2(b, a)
    c = 0
    for k in range(2):
        t = th / 0.7854
        if k == 1:
            t = t + 0.5
        n = floor(t + 0.5)
        f = (t - n) * 0.7854
        long = 0.29 - 0.09 * (n % 2 > 0.5) - 0.13 * k
        l, s = d * cos(f), d * sin(f)
        w = 0.042 * (1 - k * 0.3) * min(l / 0.05, (long - l) / max(long - 0.05, 0.01))
        e = w - abs(s)
        if l < long and (k == 0 or c < 0.5):
            c = max(c, smoothstep(abs(e), 0.0055, 0.0025))
            if e > 0 and s > 0:
                h = abs(l * 95 - floor(l * 95) - 0.5) * 2
                c = max(c, smoothstep(h, 0.25, 0.6))
    for r in range(3):
        c = max(c, smoothstep(abs(d - (0.315 + 0.018 * r * (1 + 0.5 * (r == 2)))), 0.0045, 0.002))
    tick = abs(th / 6.2832 * 64 - floor(th / 6.2832 * 64) - 0.5)
    c = max(c, smoothstep(tick, 0.09, 0.04) * (d > 0.315) * (d < 0.333))
    out_ = smoothstep(d, 0.385, 0.395)
    q = min(0.5 - abs(a), 0.5 - abs(b))
    v = b * 20 + 0.75 * sin(6.2832 * 5 * x + 1.2 * sin(6.2832 * 5 * x))
    g = abs(v - floor(v) - 0.5) * 2
    wash = smoothstep(g, 0.6, 0.8) * smoothstep(noise(x, y, 0.09, 0.03, 2581), -0.5, -0.2)
    c = max(c, wash * out_ * (q > 0.048))
    s = (a * 34 + b * 34)
    rope = abs(s + 14 * q - floor(s + 14 * q) - 0.5) * 2
    rope = max(smoothstep(rope, 0.7, 0.88) * (q < 0.036) , smoothstep(abs(q - 0.038), 0.003, 0.0014))
    return max(c, rope), noise(x, y, 0.2, 0.2, 2582)

s    = scratch()
fib  = aniso_noise(scale=(90, 6), octaves=4, gain=0.7, seed=2591)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=2592)
pore = scratches(count=300, length=(0.01, 0.035), width=0.0012, angle=90, angle_spread=8, seed=2593)
fine = fbm(freq=80, octaves=4, gain=0.8, seed=2594)
bone = mix("#d9c69c", "#f0e6cc", 0.45 * soft + 0.35 * fib + 0.25 * fine)
bone = mix(bone, "#a88c5e", pore * 0.45)
col  = mix(bone, "#2b2826", (s.cut * ink * (0.85 + 0.3 * soft)).clamp())
material(relief=0.0035, tile_size=0.1, base=surface(albedo=col, roughness=0.2 + 0.1 * fine + 0.25 * s.cut, height=0.6 + 0.1 * soft - 0.4 * s.cut - 0.12 * pore))
