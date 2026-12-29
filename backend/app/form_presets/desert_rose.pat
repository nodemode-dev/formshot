# Desert rose, 15 cm across: sand-coloured gypsum blades standing on edge and crossing in rosettes like stone petals

sand_ = 0.6        # sand on the blades
@pixel(units=4, out="high id lit edge")
def rose(x, y):
    best, who, lt, ed = 0, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            me = 1 + u + 4 * v
            px, py = x - i - 0.5 - 0.8 * (rnd(u, v, 3430) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, 3431) - 0.5)
            an = 6.2832 * rnd(u, v, 3432)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            R = 0.5 + 0.35 * rnd(u, v, 3421)
            for q in range(6):
                a = 0.5236 * q + 0.5 * (rnd(q, me, 3422) - 0.5)
                ox, oy = 0.5 * R * (rnd(q + 9, me, 3423) - 0.5), 0.5 * R * (rnd(q + 19, me, 3424) - 0.5)
                ex, ey = (qx - ox) * cos(a) + (qy - oy) * sin(a), (qy - oy) * cos(a) - (qx - ox) * sin(a)
                L = R * (0.6 + 0.4 * rnd(q, me, 3425))
                ey += 0.25 * ex * ex * (rnd(q, me, 3426) - 0.5) * 2
                c = 1 - (ex / L) ** 2
                if c > 0:
                    top = (0.62 + 0.38 * rnd(q, me, 3427)) * sqrt(c)
                    sl = 2.6 + 2.5 * rnd(q, me, 3428)
                    z = top - abs(ey - 0.02) * (sl if ey > 0.02 else 7.0)
                    if z > best:
                        best, who, lt, ed = z, q + 7 * me, (0.5 + 0.5 * rnd(q, me, 3429)), smoothstep(top - z, 0.07, 0)
    return best, who, lt, ed
r = rose()
grit = fbm(freq=70, octaves=5, gain=0.8, seed=3435)
d = fine_detail(size=0.025, specks=0.5, pits=0.15, seed=3436)
hue = palette(colors=[(0, "#c49a72"), (0.4, "#d8b48c"), (0.7, "#b08058"), (0.92, "#e2c9a6")], size=0.14, seed=3437)
stone = hue * (0.55 + 0.5 * r.high.clamp()) * (0.8 + 0.3 * r.lit) * mix(1, 0.6 + 0.8 * grit, sand_)
stone = mix(stone, "#efdcc0", 0.6 * r.edge) * (0.7 + 0.6 * d.tone)
material(relief=0.13, tile_size=0.15, base=surface(albedo=stone, roughness=0.62 + 0.25 * sand_ * grit + 0.08 * d.tone, height=0.08 + 0.82 * r.high + 0.05 * sand_ * grit + 0.03 * d.height))
