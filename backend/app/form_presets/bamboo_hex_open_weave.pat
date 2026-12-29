# Hexagonal open weave, 28 cm across: kagome lattice of split bamboo with star crossings and six-sided holes, japanese basket
gloss = 0.5        # shine of the bamboo
@pixel(units=7, out="height id skin")
def kagome(x, y):
    v = y * 8 / 7
    best, me, sk = 0, 0, 0
    f = (v, x - v / 2 + 0.5, x + v / 2)
    for n in range(3):
        t = f[n]
        i = floor(t + 0.5)
        a = (t - i) * (0.866 if n < 1 else 0.89) / 0.145
        if abs(a) < 1:
            s = f[(n + 1) % 3] * 1.0
            o = f[(n + 2) % 3] * 1.0
            near1, near2 = abs(s - floor(s + 0.5)), abs(o - floor(o + 0.5))
            z = 0.5 + 0.22 * smoothstep(near1, 0.34, 0.12) - 0.2 * smoothstep(near2, 0.34, 0.12) + 0.1 * sqrt(1 - a * a)
            if z > best:
                best, me, sk = z, 1 + n * 30 + (0 if n > 0 else i % 8), a
    return best, me, sk
k    = kagome()
r    = tile_random(k.id, seed=841).value
d    = fine_detail(id=k.id, size=0.03, specks=0.3, pits=0.15, seed=842)
hole = k.height.smoothstep(0.1, 0.02)
cane = (1 - 0.25 * k.skin.pow(2)) * mix("#b08a4a", "#dfc588", (0.6 * r + 0.5 * d.tint).clamp()) * (0.5 + 0.8 * d.tone) * (0.4 + 0.6 * k.height.smoothstep(0.1, 0.7))
material(relief=0.014, tile_size=0.28, base=surface(albedo=mix(cane, "#241c15", hole), roughness=mix(0.6 - 0.3 * gloss + 0.15 * d.tone, 0.9, hole), height=k.height + 0.02 * d.height, opacity=1 - hole))
