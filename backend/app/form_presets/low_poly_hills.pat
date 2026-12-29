# Low-poly hills, 8 m across: landscape of flat triangles, each one a shade of green, straw or grey rock by its height and slope
steep = 0.6        # height of the hills
@helper
def lie(i, j):
    a, b = i % 14, j % 14
    return 0.5 + 0.42 * noise(a + 0.5, b + 0.5, 6, 6, 601) + 0.28 * noise(a + 0.5, b + 0.5, 2.6, 2.6, 602) + 0.1 * (rnd(a, b, 603) - 0.5)
@pixel(units=14, out="height id mean gx gy")
def facets(x, y):
    x, y = x + 0.37, y + 0.41
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    p, q, r, s = lie(i, j), lie(i + 1, j), lie(i, j + 1), lie(i + 1, j + 1)
    if (i + j) % 2 == 0:
        if a > b:
            return p + (q - p) * a + (s - q) * b, 1 + (i % 14) * 2 + 40 * (j % 14), (p + q + s) / 3, q - p, s - q
        return p + (r - p) * b + (s - r) * a, 2 + (i % 14) * 2 + 40 * (j % 14), (p + r + s) / 3, s - r, r - p
    if a + b < 1:
        return p + (q - p) * a + (r - p) * b, 1 + (i % 14) * 2 + 40 * (j % 14), (p + q + r) / 3, q - p, r - p
    return s + (r - s) * (1 - a) + (q - s) * (1 - b), 2 + (i % 14) * 2 + 40 * (j % 14), (q + r + s) / 3, s - r, s - q
f    = facets()
r    = tile_random(f.id, seed=604).value
fine = fbm(freq=60, octaves=4, gain=0.8, seed=605)
hue  = ramp(f.mean + 0.08 * (r - 0.5), [(0, "#3f8a5c"), (0.36, "#5fa850"), (0.5, "#8fbe58"), (0.6, "#c9c070"), (0.68, "#a39a86"), (0.8, "#d8d8d0")], interpolation="constant")
col  = hue * (0.92 + 0.14 * r + 0.75 * (f.gx + f.gy)).clamp(0.45, 1.3) * (0.95 + 0.1 * fine)
material(relief=.11 * 1, tile_size=8.0, base=surface(albedo=col, roughness=0.8 + 0.1 * fine, height=f.height * (0.3 + steep)))
