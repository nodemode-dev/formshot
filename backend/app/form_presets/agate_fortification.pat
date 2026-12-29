# Fortification agate, 15 cm across: angular bands folded in points like the walls of an old star fort, brick red, cream and grey round a crystal heart

walls = 9          # bands from rim to heart (5 to 14)
@pixel(units=2, out="z id sharp")
def fort(x, y):
    f1, f2, who = 9, 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 4) % 2, (j + 4) % 2
            px, py = x - i - 0.5 - 0.4 * (rnd(u, v, 2001) - 0.5), y - j - 0.5 - 0.4 * (rnd(u, v, 2002) - 0.5)
            me = 1 + u + 2 * v
            top = 0
            for q in range(7):
                a = 6.2832 * (q + 0.75 * rnd(q, me, 2003)) / 7
                far = 0.75 + 0.45 * rnd(q, me, 2004)
                top = max(top, (px * cos(a) + py * sin(a)) / far)
            r = 0.86 * top + 0.14 * hypot(px, py)
            if r < f1:
                f2, f1, who = f1, r, me
            elif r < f2:
                f2 = r
    return f1 + 0.018 * fbm(x, y, 0.16, 0.16, 2005, 3), who, f2 - f1
f = fort()
@pixel(units=32, out="wide thin")
def wall_(x, y, t, who):
    q = t * 2 * walls
    return noise(q, who * 1.9, 0.9, 1, 2006), noise(q, who * 2.7, 0.22, 1, 2007)
w = wall_(f.z, f.id)
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2008)
heart = (0.17 - f.z).smoothstep(0, 0.012)
crys = worley(scale=70, bend=0.15, seed=2009)
band = ramp(0.5 + 0.5 * w.wide + 0.17 * w.thin, [(0.06, "#6d2a1f"), (0.24, "#a8492f"), (0.4, "#d99a6b"), (0.55, "#f0e6d4"), (0.7, "#b6b4b2"), (0.85, "#8a5a49"), (1, "#e8cfae")])
stone = mix(band, mix("#a9a6b0", "#efedf0", tile_random(crys.id, seed=2010).value), heart)
stone = mix(stone, "#6b3a28", 0.75 * (0.05 - f.sharp).smoothstep(0, 0.04)) * (0.78 + 0.44 * d.tone)
material(relief=0.0004, tile_size=0.15, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
