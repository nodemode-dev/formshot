# Pixel-art grass, 4 m across: three greens laid in blocky tufts, dithered shade, red and white flowers of a few pixels
@pixel(units=64, out="k id")
def art(x, y):
    X, Y = floor(x + 0.5) % 64, floor(y + 0.5) % 64
    c = 1
    f = noise(X + 0.5, Y + 0.5, 18, 18, 711)
    dith = (X + Y) % 2
    if f > 0.18 or (f > 0.02 and dith == 0):
        c = 2
    for m in range(3):
        for n in range(3):
            i, j = floor(X / 6) + m - 1, floor(Y / 6) + n - 1
            u, v = (i + 11) % 11, (j + 11) % 11
            cx, cy = 6 * i + floor(4 * rnd(u, v, 712)), 6 * j + floor(4 * rnd(u, v, 713))
            a, b = X - cx, Y - cy
            t = rnd(u, v, 714)
            if i < 10 and j < 10 and i >= 0 and j >= 0:
                if t < 0.55:
                    if (a == 0 and b >= -2 and b <= 1) or (abs(a) == 1 and b >= -1 and b <= 0) or (abs(a) == 2 and b == -2):
                        c = 3
                    if b == 1 and abs(a) == 1:
                        c = 0
                elif t > 0.88:
                    if abs(a) + abs(b) == 1:
                        c = 4 + (t > 0.94)
                    if a == 0 and b == 0:
                        c = 6
                    if a == 0 and b == 2:
                        c = 0
    return c, 1 + c
s    = art()
crt  = 0.3         # gaps between the pixels
@pixel(units=64, out="e")
def grid(x, y):
    return max(abs(x - floor(x + 0.5)), abs(y - floor(y + 0.5)))
gap  = grid().e.smoothstep(0.42, 0.48) * crt
fine = fbm(freq=80, octaves=3, gain=0.8, seed=7)
col  = ramp(s.k / 7, [(0, "#2c6b48"), (0.0714, "#48924a"), (0.2143, "#5dab4e"), (0.3571, "#97d45e"), (0.5, "#e2506a"), (0.6429, "#efece4"), (0.7857, "#f4cd4a")], interpolation="constant")
material(relief=0.01, tile_size=4.0, base=surface(albedo=col * (0.94 + 0.1 * fine) * (1 - 0.35 * gap), roughness=0.82 + 0.1 * fine, height=0.1 * s.k - 0.1 * gap))
