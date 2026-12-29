# Pixel-art planks, 4 m across: boards eight pixels high with dotted grain, light upper lines, nail pixels and staggered ends
@pixel(units=64, out="k id")
def art(x, y):
    X, Y = floor(x + 0.5) % 64, floor(y + 0.5) % 64
    j = floor(Y / 8)
    b = Y % 8
    o = floor(rnd(j, 1, 721) * 4) * 8
    i = floor(((X + o) % 64) / 32)
    a = (X + o) % 32
    k = rnd(i, j, 722)
    c = 2 + (k > 0.45) + (k > 0.8)
    g = floor(X / 2 + 11 * rnd(b + 8 * j, 2, 723))
    if rnd(floor((X + 7 * b) / 5) % 64, Y, 724) > 0.74:
        c -= 1
    kx, ky = floor(6 + 18 * rnd(i, j, 725)), 3
    if k < 0.4:
        q = abs(a - kx) + abs(b - ky)
        if q == 2:
            c = 1
        if q < 2:
            c = 2 - (q < 1)
    if b == 0:
        c += 1
    if b == 7 or a == 31:
        c = 0
    if (a == 1 or a == 29) and (b == 2 or b == 5):
        c = 5.5
    return c, 1 + i + 2 * j
s    = art()
crt  = 0.3         # gaps between the pixels
@pixel(units=64, out="e")
def grid(x, y):
    return max(abs(x - floor(x + 0.5)), abs(y - floor(y + 0.5)))
gap  = grid().e.smoothstep(0.42, 0.48) * crt
fine = fbm(freq=80, octaves=3, gain=0.8, seed=7)
col  = ramp(s.k / 6.5, [(0, "#4a2c2a"), (0.077, "#7a4a34"), (0.23, "#9a643c"), (0.385, "#b87f48"), (0.54, "#d29c5a"), (0.692, "#e6bd78"), (0.8, "#6a7484")], interpolation="constant")
material(relief=0.01, tile_size=4.0, base=surface(albedo=col * (0.94 + 0.1 * fine) * (1 - 0.45 * gap), roughness=0.72 + 0.1 * fine, height=0.13 * s.k.clamp(0, 4) - 0.1 * gap))
