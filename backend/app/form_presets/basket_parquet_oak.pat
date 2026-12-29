# Mosaic parquet, 1.2 m across: five oak fingers to a square, squares turned against each other, dark old wax in the seams
wax = 0.5          # dark wax gathered in the seams
@pixel(units=8, out="height id uv edge")
def fingers(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    if (i + j) % 2 > 0.5:
        a, b = b, a
    n = floor(b * 5)
    f = b * 5 - n
    e = min(min(a, 1 - a), min(f, 1 - f) / 5)
    return smoothstep(e, 0.003, 0.014), 1 + n + 5 * (i + 8 * j), (a, f), e
b    = fingers()
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=6, ring_warp=0.35, fiber_scale=260, fiber_strength=0.55, knots=0.02, checks=0.05, seed=2)
r, s = tile_random(b.id, seed=3).value, tile_random(b.id, seed=4).value
wood = ramp(w.grain, [(0, "#7c4f2a"), (0.45, "#a16c3c"), (1, "#c08f59")]) * mix("#dcb48c", "#fff3df", r) * (0.72 + 0.4 * s)
seam = (0.05 - b.edge).smoothstep(0, 0.05) * fbm(freq=12, octaves=6, gain=0.7, seed=5).smoothstep(0.3, 0.65)
wood = mix(wood, "#33200f", seam * wax)
material(relief=0.0012, tile_size=1.2, base=surface(albedo=mix("#20140b", wood, b.height), roughness=0.36 + 0.12 * (1 - w.grain) + 0.2 * seam, height=0.75 * b.height + 0.15 * r + 0.1 * w.height))
