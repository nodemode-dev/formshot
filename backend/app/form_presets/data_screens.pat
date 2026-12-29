# Screen wall, 1.2 m across: rows of glowing glyph blocks, bars and gridlines in amber and cyan on black glass
glow = 0.6         # screen brightness
@pixel(units=48, out="ink hue")
def screen(x, y):
    px, py = floor(x / 16), floor(y / 12)
    a, b = x - 16 * px, y - 12 * py
    k = px + 3 * py
    typ = floor(rnd(px, py, 1) * 4)
    ink = 0
    if a < 0.35 or b < 0.35:
        ink = 0.35
    elif a > 1 and b > 1 and a < 15.3 and b < 11.3:
        if typ == 0:
            i, j = floor(a), floor(b)
            u, v = floor((a - i) * 4), floor((b - j) * 5)
            if u < 3 and v < 4 and rnd(j, k, 3) * 14 > i - 2:
                ink = rnd(i * 7 + u, j * 9 + v + 50 * k, 4) > 0.42
        elif typ == 1:
            i = floor(a * 1.0)
            hgt = 1.5 + 8.5 * rnd(i, k, 5)
            if a - i > 0.18 and 11.2 - b < hgt:
                f = b * 2 - floor(b * 2)
                ink = 0.85 * (f > 0.25)
        elif typ == 2:
            w = 6 + 2.6 * sin(a * 0.9 + 5 * rnd(k, 1, 6)) * sin(a * 0.35 + k) + 0.6 * noise(x, 0, 0.8, 9, 7)
            ink = smoothstep(abs(b - w), 0.28, 0.1)
            if abs(a * 0.5 - round(a * 0.5)) < 0.04 or abs(b * 0.5 - round(b * 0.5)) < 0.04:
                ink = max(ink, 0.22)
        else:
            r, th = hypot(a - 8, b - 6), atan2(b - 6, a - 8)
            ink = 0.8 * smoothstep(abs(r - 4.4), 0.22, 0.08)
            ink = max(ink, 0.6 * (r > 2.4 and r < 3.7 and th / 6.2832 + 0.5 < rnd(k, 2, 8)))
            ink = max(ink, 0.9 * (r < 0.8))
    return ink, rnd(px, py, 9) > 0.6
s    = screen()
scan_ = waves(shape="sine", freq=(0, 64))
soft = fbm(freq=4, octaves=6, gain=0.62, seed=1)
halo = s.ink.blur(0.006)
col  = mix("#5fe6f0", "#ffb648", s.hue)
material(relief=0.001, tile_size=1.2, base=surface(albedo=mix("#1f252b", col * 0.8, s.ink), roughness=0.08 + 0.16 * soft.smoothstep(0.5, 0.75), height=0.5 + 0.06 * scan_, emissive=col * (s.ink * (0.8 + 0.3 * scan_) + 0.25 * halo) * glow * 3))
