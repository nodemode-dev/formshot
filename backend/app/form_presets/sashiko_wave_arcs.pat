# Wave sashiko, 16 cm across: overlapping fans of three stitched arcs like calm waves, pale thread on washed grey-blue cotton
fade = 0.4         # washed-out patches
@pixel(units=4, out="thread along")
def stitches(x, y):
    best, al, top_ = 0, 0, 0
    for k in range(3):
        if top_ == 0:
            r0 = floor(y * 2) + 2 - k
            off = 0.5 * (r0 % 2)
            i = floor(x - off)
            dx, dy = x - i - off - 0.5, r0 * 0.5 - y
            r = hypot(dx, dy)
            if r < 0.5 and dy >= 0 and dy < 0.5:
                top_ = 1
                for q in range(3):
                    rr = 0.485 - 0.15 * q
                    n = 9 - 3 * q
                    a = atan2(dy, dx) / 3.14159 * n
                    f = a - floor(a) - 0.5
                    on = smoothstep(abs(f), 0.36, 0.28) * sqrt(max(1 - ((r - rr) / 0.026) ** 2, 0))
                    if on > best:
                        best, al = on, a
    return best, al
s    = stitches()
w    = fbm(freq=128, octaves=4, gain=1.0, seed=455)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=507)
gx, gy = aniso_noise(scale=(200, 40), octaves=2, gain=0.8, seed=74), aniso_noise(scale=(40, 200), octaves=2, gain=0.8, seed=241)
plain = mix(mix("#5c7388", "#8199ab", gx), "#a9b8c0", soft.smoothstep(0.45, 0.8) * fade * 0.7)
dip  = s.thread.blur(0.007)
yarn = mix("#dcd8cc", "#f1eee4", (0.45 * w + 0.55 * (0.5 + 0.5 * sin(6.2832 * s.along * 3))).clamp())
body = mix(plain * (0.7 + 0.3 * gx + 0.3 * gy) * (1 - 0.35 * dip * (1 - s.thread)), yarn, s.thread.smoothstep(0.05, 0.4))
material(relief=0.005, tile_size=0.16, base=surface(albedo=body, roughness=0.86 - 0.1 * s.thread, height=0.4 + 0.12 * (gx + gy) * 0.5 + 0.12 * soft - 0.35 * dip + 0.55 * s.thread))
