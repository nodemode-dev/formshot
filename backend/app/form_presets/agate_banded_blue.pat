# Blue banded agate, 12 cm across: pale blue and white threads of chalcedony running side by side in soft waves, lacy and dense

bands = 14         # broad bands across the piece (8 to 22)
@pixel(units=8, out="t")
def lay(x, y):
    a = 6.2832 / 8
    w = 0.9 * sin(a * x + 0.9 * sin(a * y)) + 0.35 * sin(a * 3 * x - a * y + 1)
    lobe = abs(sin(a * 2 * (x + 0.4 * noise(x, y, 4, 4, 2021)) + 0.8))
    return y + 0.7 * w + 0.75 * lobe * (0.6 + 0.4 * sin(a * y + 2)) + 0.03 * fbm(x, y, 0.6, 0.6, 2022, 3)
@pixel(units=8, out="wide thin")
def band(x, y, t):
    k = floor(bands / 2) * 2
    return noise(1.3, t, 8, 5 / k, 2023), 0.5 + 0.5 * sin(6.2832 * t * k + 4 * noise(2.1, t, 8, 0.8, 2024))
b = band(lay())
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2025)
mist = fbm(freq=4, octaves=6, gain=0.55, seed=2026)
v = 0.5 + 0.62 * b.wide + 0.34 * (b.thin - 0.5) + 0.2 * (mist - 0.5)
stone = ramp(v, [(0.08, "#3f5f8f"), (0.28, "#7596bd"), (0.45, "#b3c6da"), (0.6, "#ebedec"), (0.76, "#96aeca"), (0.95, "#5a78a6")]) * (0.82 + 0.36 * d.tone)
material(relief=0.0004, tile_size=0.12, base=surface(albedo=stone, roughness=0.06 + 0.05 * d.tone + 0.04 * b.thin, height=0.5 + 0.05 * d.height + 0.03 * b.thin))
