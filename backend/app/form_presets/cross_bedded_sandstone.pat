# Cross-bedded sandstone, 3 m across: an old dune cut open: sweeping slanted sand layers sliced off by the next set, wind-worn edges

worn = 0.6         # how far the soft layers have worn back
@pixel(units=6, out="lam seam who")
def dunes(x, y):
    y1 = y + 0.28 * sin(6.2832 * (x / 6 + 0.2)) + 0.12 * fbm(x, y, 3, 3, 741, 3)
    k = floor(y1)
    f = y1 - k
    r = (k + 12) % 6
    f2 = f + 0.16 * noise(x, r * 1.7, 2, 1, 742)
    way = 1 if rnd(r, 0, 743) > 0.4 else -1
    slope = 1.6 + 1.2 * rnd(r, 1, 744)
    t = x * way + slope * (1 - f2) ** 1.9 + 0.05 * fbm(x, y, 0.8, 0.8, 745, 3)
    lam = 0.6 * noise(t * 1.0, r, 0.09, 1, 746 ) + 0.5 * noise(t, r, 0.3, 1, 747) + 0.3 * noise(t, r, 0.035, 1, 748)
    return lam, min(f, 1 - f), r + 1
b = dunes()
own = tile_random(b.who, seed=749).value
sand = fbm(freq=120, octaves=4, gain=0.9, seed=750)
d = fine_detail(size=0.015, specks=0.6, pits=0.35, seed=751)
hue = ramp(0.5 + 0.4 * b.lam + 0.25 * (own - 0.5), [(0.1, "#8e4226"), (0.35, "#bb6d40"), (0.55, "#d6955f"), (0.75, "#e5b887"), (0.95, "#a9552f")])
seam = (0.05 - b.seam).smoothstep(0, 0.04)
stone = mix(hue, "#7a3b24", 0.5 * seam) * (0.45 + 0.65 * d.tone + 0.45 * sand)
material(relief=0.03, tile_size=3, base=surface(albedo=stone, roughness=0.92 + 0.05 * d.tone, height=0.5 + worn * 0.4 * b.lam + 0.05 * sand + 0.08 * d.height - 0.3 * seam))
