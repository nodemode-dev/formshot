# Garnet mica schist, 30 cm across: wine-red garnets standing out of wavy silver mica that shimmers like fish skin

sheen = 0.6        # silver of the mica
@pixel(units=6, out="dome id face flow")
def stones(x, y):
    best, who, fc, t = 0, 0, 0, y
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            if rnd(u, v, 168) < 0.6:
                me = 1 + u + 6 * v
                px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 165) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 166) - 0.5)
                an = 6.2832 * rnd(u, v, 167)
                qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                r0 = 0.1 + 0.2 * rnd(u, v, 161) ** 2
                t -= sign(py) * r0 * 1.0 * exp(-px * px / (r0 * r0 * 5)) * exp(-abs(py) / (1.6 * r0)) * min(1, abs(py) * 12)
                top, k = 9, 0
                for q in range(6):
                    a = 1.0472 * q
                    c = 1.05 * r0 - (qx * cos(a) + qy * sin(a))
                    if c < top:
                        top, k = c, q
                z = min(top / r0, 0.62)
                if z > best:
                    best, who, fc = z, me, k
    return best, who, fc, t
g = stones()
@pixel(units=6, out="wave scale")
def mica(x, y, t):
    b = t + 0.12 * sin(6.2832 * (x + 0.3 * sin(6.2832 * y / 3))) * (0.6 + 0.6 * noise(x, y, 2, 2, 171))
    return noise(x, b, 1.3, 0.14, 172) + 0.6 * noise(x, b, 0.5, 0.06, 173), noise(x, b, 0.14, 0.035, 174)
m = mica(g.flow)
d = fine_detail(size=0.014, specks=0.6, pits=0.1, seed=175)
red = (g.dome > 0.02) * 1.0
silver = ramp(0.5 + 0.36 * m.wave + 0.25 * m.scale, [(0.12, "#4c4b48"), (0.45, "#8b8983"), (0.7, "#b9b6ae"), (0.95, "#dcd9d0")])
garnet = mix("#4f1a1f", "#8c3338", 0.4 * tile_random(g.face + 7 * tile_random(g.id, seed=176).value, seed=177).value + 0.6 * d.tint)
stone = mix(silver, garnet, red) * (0.6 + 0.8 * d.tone)
material(relief=0.02, tile_size=0.3, base=surface(albedo=stone, roughness=mix(0.6 - 0.3 * sheen * (0.5 + 0.5 * m.scale), 0.25, red) + 0.1 * d.tone,
    height=0.3 + 0.08 * m.wave + 0.03 * m.scale + 0.05 * d.height + 0.62 * g.dome))
