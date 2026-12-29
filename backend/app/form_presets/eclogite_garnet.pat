# Eclogite, 12 cm across: round red garnets like berries in bright grass-green stone, each with a dark skin

berries = 0.75     # how many garnets
@pixel(units=8, out="z id")
def berry(x, y):
    best, who = 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 16) % 8, (j + 16) % 8
            me = 1 + u + 8 * v
            px, py = x - i - 0.5 - 0.8 * (rnd(u, v, 824) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, 825) - 0.5)
            an = 6.2832 * rnd(u, v, 826)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r0 = 0.16 + 0.3 * rnd(u, v, 821)
            fc = 0
            for q in range(4):
                a = 0.7854 * q
                fc = max(fc, abs(qx * cos(a) + qy * sin(a)))
            z = (fc + 0.03 * fbm(x, y, 0.15, 0.15, 822, 3)) / r0
            if rnd(u, v, 823) > 0.85:
                z += 0.4
            if z < best:
                best, who = z, me
    return best, who
@pixel(units=26, out="edge id a b")
def grass(x, y):
    f1, f2, who, ba, bb = 9, 9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 52) % 26, (j + 52) % 26
            me = 1 + u + 26 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 828) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 829) - 0.5)
            an = 6.2832 * rnd(u, v, 830)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            w = hypot(qx * 0.55, qy * 1.5)
            if w < f1:
                f2, f1, who, ba, bb = f1, w, me, qx, qy
            elif w < f2:
                f2 = w
    return f2 - f1, who, ba, bb
b = berry()
g = grass()
own = tile_random(b.id, seed=831).value
on = (1 - b.z).smoothstep(0, 0.05) * (berries + 0.05 > tile_random(b.id, seed=832).value)
skin = on * (b.z - 0.82).smoothstep(0, 0.08)
crack = fractures(mode="network", scale=30, width=0.0022, wiggle=0.4, branches=0, rough=0.3, seed=833).depth
d = fine_detail(size=0.02, specks=0.4, pits=0.06, seed=834)
one = tile_random(g.id, seed=835).value
green = ramp(one, [(0, "#55803f"), (0.4, "#6b964a"), (0.7, "#7fa85b"), (0.9, "#a5c07f"), (1, "#3b5f3a")]) * (0.8 + 0.3 * g.edge)
red = mix("#7d1f26", "#b8443c", own) * (1 - 0.45 * crack)
stone = mix(mix(green, red, on), "#3a2320", 0.75 * skin) * (0.62 + 0.76 * d.tone)
material(relief=0.0015, tile_size=0.12, base=surface(albedo=stone, roughness=mix(0.3, 0.12, on) + 0.1 * d.tone, height=0.5 + 0.1 * d.height + 0.08 * on))
