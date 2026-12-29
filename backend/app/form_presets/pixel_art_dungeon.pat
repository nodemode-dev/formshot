# Pixel-art dungeon floor, 4 m across: slabs drawn in sixteen-pixel squares, light top-left edges, dark bottom edges, cracks and moss pixels
@pixel(units=64, out="k id")
def art(x, y):
    X, Y = floor(x + 0.5) % 64, floor(y + 0.5) % 64
    i, j = floor(X / 16), floor(Y / 16)
    a, b = X % 16, Y % 16
    k = rnd(i, j, 701)
    if k > 0.55:
        i2, j2 = floor(a / 8), floor(b / 8)
        a, b = (a % 8) * 2, (b % 8) * 2
        k = rnd(2 * i + i2, 2 * j + j2, 702)
        c = 3 + (rnd(X, Y, 703) > 0.8) - (rnd(X, Y, 704) > 0.85)
        w = 14
    else:
        c = 3 + (rnd(X, Y, 703) > 0.86) - (rnd(X, Y, 704) > 0.9)
        w = 15
        p = 8 + floor(3 * noise(Y + 0.5, 8 * i + 3 * j, 4, 4, 705)) + floor(b / 5)
        if k < 0.2 and a == p and b > 2 and b < 13:
            c = 1
    c += (k * 7 - floor(k * 7) > 0.6)
    if a < 1 or b < 1:
        c = 5
    if a >= w or b >= w:
        c = 1
    if (a >= w and b >= w) or (a < 1 and b >= w) or (b < 1 and a >= w):
        c = 0
    if c < 2 and noise(X + 0.5, Y + 0.5, 12, 12, 706) > 0.28 and rnd(X, Y, 707) > 0.35:
        c = 6 + (rnd(X, Y, 708) > 0.6)
    return c, 1 + i + 8 * j
s    = art()
crt  = 0.3         # gaps between the pixels
@pixel(units=64, out="e")
def grid(x, y):
    return max(abs(x - floor(x + 0.5)), abs(y - floor(y + 0.5)))
gap  = grid().e.smoothstep(0.42, 0.48) * crt
fine = fbm(freq=80, octaves=3, gain=0.8, seed=7)
col  = ramp(s.k / 8, [(0, "#2a2838"), (0.0625, "#3d3b50"), (0.1875, "#565570"), (0.3125, "#6e6f88"), (0.4375, "#85889e"), (0.5625, "#a6acba"), (0.6875, "#4f8a4c"), (0.8125, "#7fb857")], interpolation="constant")
material(relief=0.012, tile_size=4.0, base=surface(albedo=col * (0.94 + 0.1 * fine) * (1 - 0.5 * gap), roughness=0.8 + 0.1 * fine, height=0.15 * s.k.clamp(0, 5) - 0.1 * gap))
