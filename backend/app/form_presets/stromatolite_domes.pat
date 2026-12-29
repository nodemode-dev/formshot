# Stromatolite, 50 cm across: fossil algae mats: stacked arches side by side, layer on layer of red, ochre and grey

high = 0.55        # how high the domes arch
@pixel(units=5, out="t gap who")
def domes(x, y, k):
    x += 0.18 * fbm(x, y, 1.6, 1.6, 291, 3)
    f1, f2, c = 9, 9, 0
    for m in range(4):
        i = floor(x) + m - 1
        u = (i + 10) % 5
        p = x - i - 0.5 - 0.5 * (rnd(u, 0, 292) - 0.5) - 0.12 * noise(0, y, 1, 1.6, 293 + u)
        e = abs(p) / (0.8 + 0.5 * rnd(u, 1, 294))
        if e < f1:
            f2, f1, c = f1, e, u
        elif e < f2:
            f2 = e
    r = min(f1 / 0.62, 1)
    t = y - 0.9 * k * (1 - sqrt(max(1 - r * r * 0.95, 0))) + 0.05 * fbm(x, y, 0.3, 0.3, 296, 4) + rnd(c, 2, 297)
    return t, f2 - f1, c + 1
s = domes(k=high)
@pixel(units=5, out="lam fine")
def mats(x, y, t, w):
    return rnd((floor(t * 9 + 0.4 * sin(t * 6.2832 * 2)) + 450) % 45, 0, 298), 0.5 + 0.5 * noise(x, t, 0.8, 0.03, 299)
m = mats(s.t, s.who)
d = fine_detail(size=0.02, specks=0.45, pits=0.15, seed=300)
gap = (0.07 - s.gap).smoothstep(0, 0.05)
mat_ = ramp(0.8 * m.lam + 0.2 * m.fine, [(0.05, "#5d2f28"), (0.25, "#9a4f38"), (0.45, "#c48a58"), (0.62, "#8c7a6c"), (0.8, "#d9bd93"), (0.95, "#6b5f5b")])
stone = mix(mat_ * (0.7 + 0.45 * m.fine), "#5e5148", 0.8 * gap) * (0.62 + 0.76 * d.tone)
material(relief=0.006, tile_size=0.5, base=surface(albedo=stone, roughness=0.42 + 0.2 * d.tone + 0.15 * gap, height=0.5 + 0.1 * m.lam + 0.12 * m.fine + 0.1 * d.height - 0.2 * gap))
