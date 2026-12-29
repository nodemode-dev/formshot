# Crazy lace agate, 15 cm across: wild frilled bands of cream, red, ochre and grey, scalloped and twisted like crumpled lace

frills = 0.6       # how frilled the bands are
@pixel(units=6, out="t")
def lace(x, y, k):
    a = 6.2832 / 6
    b = y + 0.8 * noise(x, y, 3, 3, 2081) + 0.45 * sin(a * 2 * x + 1.4 * sin(a * y))
    d1, w1 = cells(x, y, 0.75, 2082)
    d2, w2 = cells(x + 0.3, y, 0.3, 2083)
    return b - k * (2.6 * min(d1, 0.4) + 2.2 * min(d2, 0.16) * smoothstep(noise(x, y, 1.4, 1.4, 2084), -0.3, 0.3)) + 0.02 * fbm(x, y, 0.3, 0.3, 2085, 3)
@pixel(units=6, out="wide thin")
def threads(x, y, t):
    return noise(0.7, t, 6, 0.2, 2086), noise(1.9, t, 6, 0.055, 2087)
b = threads(lace(k=frills))
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2088)
stone = ramp(0.5 + 0.6 * b.wide + 0.3 * b.thin, [(0.04, "#5f2a22"), (0.18, "#a8432c"), (0.3, "#dba765"), (0.41, "#f0e4cb"), (0.5, "#b5533a"), (0.58, "#e9d3a8"), (0.7, "#8d8d95"), (0.82, "#efe6d6"), (0.96, "#c86a45")]) * (0.76 + 0.48 * d.tone)
material(relief=0.0004, tile_size=0.15, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
