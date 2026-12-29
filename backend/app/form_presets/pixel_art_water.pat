# Pixel-art water, 4 m across: blocky blue swell with dashes of light that lie in staggered rows, dithered depths
@pixel(units=64, out="k id")
def art(x, y):
    X, Y = floor(x + 0.5) % 64, floor(y + 0.5) % 64
    f = noise(X + 0.5, Y + 0.5, 22, 12, 731) + 0.35 * noise(X + 0.5, Y + 0.5, 9, 5, 732)
    d = 0.14 * ((X + 2 * (Y % 2)) % 4) / 4 + 0.1 * (Y % 2)
    c = floor(clamp(2.0 + 2.2 * (f + d - 0.1), 0, 3))
    j = floor(Y / 4)
    o = floor(16 * rnd(j, 1, 733))
    i = floor(((X + o) % 64) / 16)
    a = (X + o) % 16
    ln = 3 + floor(8 * rnd(i, j, 734))
    b = Y % 4
    if rnd(i, j, 735) > 0.35:
        if b == 1 and a > 1 and a < 1 + ln:
            c = 4 + (rnd(i, j, 736) > 0.6)
        if b == 2 and (a == 1 or a == 1 + ln):
            c = 4
        if b == 2 and a > 1 and a < 1 + ln:
            c = max(c - 1, 0)
    return c, 1 + c
s    = art()
crt  = 0.3         # gaps between the pixels
@pixel(units=64, out="e")
def grid(x, y):
    return max(abs(x - floor(x + 0.5)), abs(y - floor(y + 0.5)))
gap  = grid().e.smoothstep(0.42, 0.48) * crt
fine = fbm(freq=80, octaves=3, gain=0.8, seed=7)
col  = ramp(s.k / 6, [(0, "#23468a"), (0.083, "#2f62ac"), (0.25, "#3f82c8"), (0.417, "#5aa4dc"), (0.583, "#96d0ec"), (0.75, "#ecf2ee")], interpolation="constant")
material(relief=0.008, tile_size=4.0, base=surface(albedo=col * (0.95 + 0.08 * fine) * (1 - 0.35 * gap), roughness=0.2 + 0.1 * fine + 0.15 * gap, height=0.12 * s.k - 0.1 * gap))
