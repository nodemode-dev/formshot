# Dendritic agate, 8 cm across: black and rust mineral trees, twig by twig, standing in milky white chalcedony like winter woods

growth = 0.6       # how far the twigs reach
@pixel(units=4, out="twig near")
def trees(x, y, k):
    best, nr = 0, 9
    i0 = floor(x)
    for r in range(2):
        for m in range(3):
            i = i0 + m - 1
            row = 2 * floor(y / 2) + 2 * r
            u, w = (i + 8) % 4, (row + 8) % 4
            bx, by = i + 0.5 + 0.5 * (rnd(u, w, 2061) - 0.5), row + 0.35 * (rnd(u, w, 2062) - 0.5)
            px, py = x - bx, by - y
            px += 0.10 * noise(x, y, 0.5, 0.5, 2063) + 0.04 * noise(x, y, 0.15, 0.15, 2064)
            py += 0.05 * noise(x, y, 0.2, 0.2, 2065)
            h = (1.0 + 0.6 * rnd(u, w, 2066)) * (0.55 + 0.75 * k)
            sx, sy, L, wd = px, py, h * 0.72, 0.022
            for q in range(6):
                t = clamp(sy / L, 0, 1)
                dd = hypot(sx, sy - t * L)
                best = max(best, smoothstep(dd, wd * (1.2 - 0.5 * t), wd * (0.7 - 0.4 * t)))
                nr = min(nr, dd)
                sy = sy - L * (0.42 + 0.12 * rnd(u, q, 2067))
                a = 0.62 + 0.25 * rnd(q, w + 5 * u, 2068)
                sx, sy = abs(sx) * cos(a) - sy * sin(a), sy * cos(a) + abs(sx) * sin(a)
                L, wd = L * 0.68, wd * 0.72
    return best, nr
t = trees(k=growth)
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2071)
milk = fbm(freq=3, octaves=7, gain=0.58, seed=2072)
frizz = fbm(freq=60, octaves=5, gain=0.75, seed=2073)
moss = ((0.045 - t.near) * 22 * frizz * 1.7 - 0.3).smoothstep(0, 0.12)
on = max(t.twig, moss)
clear = ramp(milk, [(0.25, "#c5c1ba"), (0.5, "#dedbd3"), (0.75, "#efece5")])
clear = mix(clear, "#c79a6a", 0.4 * (0.35 - t.near).smoothstep(0, 0.35) * milk)
ink = mix("#262322", "#6b3a22", (1.3 * frizz * t.near * 22).clamp())
stone = mix(clear, ink, 0.94 * on) * (0.78 + 0.44 * d.tone)
material(relief=0.0004, tile_size=0.08, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
