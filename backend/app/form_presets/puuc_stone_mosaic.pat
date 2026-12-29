# Puuc stone mosaic, 2.4 m across: Maya facade of fitted cut stones, key spirals in deep relief over a row of small banded half columns, warm limestone
grime = 0.45       # dark weathering
wear = 0.4         # broken edges
key = ["111111111111", "000000000001", "011111111101", "010000000101", "010111110101", "010100010101", "010101110101", "010100000101", "010111111101", "010000000001", "011111111111", "000000000000"]
bits = [[int(c) for c in r] for r in key]
@pixel(units=24, out="id up")
def lay(x, y):
    x, y = (x + 0) % 24, (y + 6.5) % 24
    i, j = floor(x), floor(y)
    if y >= 13:
        v = j - 13
        if v == 0 or v == 10:
            return 5000 + floor(x / 3) + 20 * j, 1.15
        k = floor(x / 1.5)
        a = (x / 1.5 - k - 0.5) * 2
        s = (v > 2) + (v > 3) + (v > 6) + (v > 7)
        g = 0.18 * ((s == 1) + (s == 3))
        return 1 + k + 20 * s, 0.15 + (0.55 + g) * sqrt(max(1 - a * a, 0)) + 0.6 * g
    if y >= 12:
        return 6000 + floor(x / 4), 0.0
    c = i % 12
    m = floor(i / 12) % 2
    if m == 1:
        c = 11 - c
    a = bits[j][c]
    return 1 + i + 24 * j, a
w    = lay()
m    = masonry(id=w.id, count=(20, 20), wear=wear, mortar=0.35, gap=0.0035, rounding=0.002, uneven=0.35, height_var=0.3, seed=861)
d    = fine_detail(id=w.id, size=0.03, specks=0.5, pits=0.5, seed=862)
hh   = m.height * 0.3 + 0.75 * w.up
age  = weather(hh, id=w.id, amount=grime, scale=0.015, run_length=0.1, seed=863)
wall = palette(id=w.id, colors=["#bfa984", "#cdb994", "#ab9571", "#d8c8a8"], size=0.08, seed=864) * (0.5 + d.tone) * (1 - 0.3 * m.gap)
wall = mix(wall, wall * mix("#ffffff", "#6b6357", 0.85), max(age.grime, 0.7 * age.runs))
material(relief=0.03, tile_size=2.4, base=surface(albedo=wall, roughness=0.92, height=hh + 0.05 * d.height))
