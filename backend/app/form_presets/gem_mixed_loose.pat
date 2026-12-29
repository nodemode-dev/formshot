# Loose cut gems, 5 cm across: a heap of cut stones in every colour: ovals, squares, triangles and drops lying over each other, facets flashing

sparkle = 0.5      # contrast between the facets
@pixel(units=6, out="high id tone")
def gem(x, y):
    best, who, tn = -9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            me = 1 + u + 6 * v
            px, py = x - i - 0.5 - 0.9 * (rnd(u, v, 3709) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, 3710) - 0.5)
            an = 6.2832 * rnd(u, v, 3711)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r0, kind = 0.46 + 0.26 * rnd(u, v, 3701), floor(5 * rnd(u, v, 3702))
            n = 8 if kind < 2 else (4 if kind == 2 else (3 if kind == 3 else 6))
            st = 1.0 + (0.45 * rnd(u, v, 3703) if kind != 3 else 0)
            sx, sy = qx / r0, qy * st / r0
            if kind == 4:
                sy = sy * (1.15 + 0.6 * sx)
            R = hypot(sx, sy)
            if R < 1.45:
                a = atan2(sy, sx) / 6.2832 * n
                k = floor(a)
                f = (a - k - 0.5) * 6.2832 / n
                c0 = R * cos(f)
                g = a + 0.5
                kg = floor(g)
                c1 = R * cos((g - kg - 0.5) * 6.2832 / n)
                rim = 1.0 if n > 4 else 0.8
                edge = max(c0 / rim, c1 / (1.02 if n > 4 else 1.05))
                if edge < 1:
                    z1, z2, z3 = 0.42, 0.95 - 0.78 * c0 / rim, 0.82 - 0.62 * c1
                    z = min(z1, min(z2, z3))
                    part = 0 if z == z1 else (1 if z == z2 else 2)
                    tx, ty = 0.7 * (rnd(u, v, 3704) - 0.5), 0.7 * (rnd(u, v, 3705) - 0.5)
                    h = z * r0 * 0.9 + 0.62 * rnd(u, v, 3706) + tx * px + ty * py
                    if h > best:
                        best, who = h, me
                        pv = floor(atan2(sy, sx) / 6.2832 * n * 2 + 0.5)
                        tn = rnd((k if part < 2 else kg) + 40 * part, me, 3707)
                        if part == 0:
                            tn = 0.35 * tn + 0.65 * rnd(pv + 40 * floor(R * 4.5), me, 3708)
    return max(best, -0.2), who, tn
g = gem()
own = tile_random(g.id, seed=3714).value
@pixel(units=6, out="color")
def dye(x, y, o, t):
    pick_ = floor(o * 9)
    a, b = "#5f0f1c", "#f08a86"
    if pick_ == 1: a, b = "#12256e", "#8fb0f0"
    if pick_ == 2: a, b = "#0f5a3c", "#9fe6bc"
    if pick_ == 3: a, b = "#a8620f", "#f0dc84"
    if pick_ == 4: a, b = "#4a2280", "#d2b0f0"
    if pick_ == 5: a, b = "#7d8c98", "#f0f0ee"
    if pick_ == 6: a, b = "#13707f", "#a9ecec"
    if pick_ == 7: a, b = "#a8285f", "#f0b8d0"
    if pick_ == 8: a, b = "#a83a12", "#f0b87c"
    return mix(a, b, t)
d = fine_detail(size=0.03, specks=0.1, pits=0.01, seed=3715)
c = dye(own, (0.5 + (0.5 + sparkle) * (g.tone - 0.5)).clamp())
stone = mix(c, "#2a2826", (g.id == 0) * 1.0) * (0.92 + 0.16 * d.tone)
material(relief=0.13, tile_size=0.05, base=surface(albedo=stone, roughness=0.05 + 0.03 * d.tone, height=0.25 + 0.6 * g.high))
