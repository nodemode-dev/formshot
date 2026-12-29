# Fishing net sashiko, 22 cm across: rows of wavy running stitch that meet and part like hanging nets, white thread on dark indigo cotton
fade = 0.4         # washed-out patches
@pixel(units=8, out="thread along")
def stitches(x, y):
    best, al = 0, 0
    for k in range(-1, 2):
        j = floor(y) + k
        w_ = 0.46 * sin(6.2832 * x / 2) * (1 - 2 * (j % 2))
        g = 0.46 * 3.1416 * cos(6.2832 * x / 2)
        d = (y - j - 0.5 - w_) / sqrt(1 + g * g)
        t = (x + 0.105 * sin(12.566 * x / 2)) * 3 + 0.5 * (j % 2)
        f = t - floor(t) - 0.5
        on = smoothstep(abs(f), 0.36, 0.28) * sqrt(max(1 - (d / 0.062) ** 2, 0))
        if on > best:
            best, al = on, t
    return best, al
s    = stitches()
w    = fbm(freq=128, octaves=4, gain=1.0, seed=798)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=550)
gx, gy = aniso_noise(scale=(200, 40), octaves=2, gain=0.8, seed=850), aniso_noise(scale=(40, 200), octaves=2, gain=0.8, seed=668)
plain = mix(mix("#1d2b4c", "#2f4676", gx), "#5a719b", soft.smoothstep(0.5, 0.8) * fade * 0.7)
dip  = s.thread.blur(0.007)
yarn = mix("#cfcabd", "#f0ece0", (0.45 * w + 0.55 * (0.5 + 0.5 * sin(6.2832 * s.along * 3))).clamp())
body = mix(plain * (0.7 + 0.3 * gx + 0.3 * gy) * (1 - 0.35 * dip * (1 - s.thread)), yarn, s.thread.smoothstep(0.05, 0.4))
material(relief=0.005, tile_size=0.22, base=surface(albedo=body, roughness=0.86 - 0.1 * s.thread, height=0.4 + 0.12 * (gx + gy) * 0.5 + 0.12 * soft - 0.35 * dip + 0.55 * s.thread))
