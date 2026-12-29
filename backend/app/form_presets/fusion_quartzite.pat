# Fusion quartzite, 2.4 m across: wild river of a stone: teal, rust, gold and cream currents that swirl and shear past each other

swirl = 0.55       # how wild the currents are
@pixel(units=6, out="t s")
def river(x, y, k):
    a = 6.2832 / 6
    d1 = k * 1.5 * noise(x, y, 3, 3, 1151)
    x1, y1 = x + d1 + 0.8 * k * sin(a * 2 * y), y + k * 1.4 * noise(x, y, 2.6, 2.6, 1152)
    y2 = y1 + 0.8 * k * sin(a * x1 * 2 + 1) + 0.35 * k * fbm(x1, y1, 1.6, 1.2, 1153, 4)
    return y2 + 0.5 * k * noise(x1, y2, 1, 0.8, 1154), x1
r = river(k=swirl)
@pixel(units=6, out="hue lam")
def currents(x, y, t, s):
    return noise(s, t, 3, 0.75, 1155), noise(s, t, 1.5, 0.06, 1156) + 0.6 * noise(s, t, 0.7, 0.025, 1157)
c = currents(r.t, r.s)
d = fine_detail(size=0.01, specks=0.5, pits=0.04, seed=1158)
stone = ramp(0.5 + 0.62 * c.hue + 0.1 * c.lam, [(0.06, "#2c4f52"), (0.24, "#5f8d86"), (0.38, "#b9c4ae"), (0.5, "#e2d5b4"), (0.62, "#c98f45"), (0.76, "#8e4527"), (0.92, "#3d2f30")])
stone = stone * (0.85 + 0.3 * c.lam) * (0.7 + 0.6 * d.tone)
material(relief=0.0006, tile_size=2.4, base=surface(albedo=stone, roughness=0.12 + 0.1 * d.tone, height=0.5 + 0.1 * d.height))
