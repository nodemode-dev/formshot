# Low-poly sea, 6 m across: faceted waves in slices of blue and turquoise, long crests cut into triangles, white foam facets on top
swell = 0.6        # height of the waves
@helper
def lie(i, j):
    a, b = i % 16, j % 16
    return 0.5 + 0.3 * sin(6.2832 * (b / 16 * 3 + a / 16) + 1.4 * noise(a + 0.5, b + 0.5, 5, 5, 611)) + 0.24 * (rnd(a, b, 612) - 0.5)
@pixel(units=16, out="height id mean gx gy edge_")
def facets(x, y):
    x, y = x + 0.37, y + 0.41
    j = floor(y)
    sh = 0.5 * (j % 2)
    b = y - j
    u = x - sh + (sh - 0.25) * 2 * b
    i = floor(u)
    a = u - i
    o = j % 2
    p, q, r, s = lie(i, j), lie(i + 1, j), lie(i + o, j + 1), lie(i + 1 + o, j + 1)
    if o < 0.5:
        r, s = lie(i, j + 1), lie(i + 1, j + 1)
        if a + b < 1:
            return p + (q - p) * a + (r - p) * b, 1 + (i % 16) * 2 + 40 * (j % 16), (p + q + r) / 3, q - p, r - p, min(min(a, b), 1 - a - b)
        return s + (r - s) * (1 - a) + (q - s) * (1 - b), 2 + (i % 16) * 2 + 40 * (j % 16), (q + r + s) / 3, s - r, s - q, min(min(1 - a, 1 - b), a + b - 1)
    r, s = lie(i, j + 1), lie(i + 1, j + 1)
    if a > b:
        return p + (q - p) * a + (s - q) * b, 1 + (i % 16) * 2 + 40 * (j % 16), (p + q + s) / 3, q - p, s - q, min(min(1 - a, b), a - b)
    return p + (r - p) * b + (s - r) * a, 2 + (i % 16) * 2 + 40 * (j % 16), (p + r + s) / 3, s - r, r - p, min(min(a, 1 - b), b - a)
f    = facets()
r    = tile_random(f.id, seed=613).value
soft = fbm(freq=5, octaves=5, seed=614)
hue  = ramp(f.mean + 0.16 * (r - 0.5) + 0.2 * f.gy, [(0, "#1d4f86"), (0.32, "#25699c"), (0.46, "#2f8ab0"), (0.58, "#4cacbe"), (0.7, "#86cfcc"), (0.8, "#e6f0ea")], interpolation="constant")
material(relief=0.09, tile_size=6.0, base=surface(albedo=hue * (0.95 + 0.16 * r + 0.5 * f.gx).clamp(0.6, 1.25), roughness=0.12 + 0.16 * r + 0.08 * soft, height=f.height * (0.3 + 0.9 * swell)))
