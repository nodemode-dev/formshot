# Shell limestone, 80 cm across: fossil arcs and spirals in beige lime mud, sawn flat, some hollow
shells = 0.6       # how many shells lie in it
@pixel(units=9, out="arc core id body")
def fossils(x, y):
    a, c, me, b = 0, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 9) % 9, (j + 9) % 9
            if rnd(u, v, 1) < 0.75:
                px, py = x - i - rnd(u, v, 2), y - j - rnd(u, v, 3)
                an = 6.2832 * rnd(u, v, 4)
                qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                sz = 0.16 + 0.5 * rnd(u, v, 5) ** 2
                dent = 0.05 * fbm(x, y, 0.4, 0.4, 6)
                r = hypot(qx, qy * (1.2 + rnd(u, v, 7))) + dent * sz
                th = atan2(qy, qx)
                turns = r / sz - 0.16 * th / 3.1416
                band = abs(turns * 3 - floor(turns * 3) - 0.5) * 2
                inside = smoothstep(sz - r, 0, 0.05 * sz)
                wall = smoothstep(band, 0.7, 0.95) * inside
                shell = max(wall, smoothstep(abs(r - sz * 0.93), 0.09 * sz, 0.03 * sz) * smoothstep(sin(th), -0.5, 0.2))
                if shell > a:
                    a, me = shell, 1 + u + 9 * v
                b = max(b, inside)
                c = max(c, inside * (1 - shell) * smoothstep(rnd(u, v, 8), 0.72, 0.76))
    return a, c, me, b
f    = fossils()
some = fbm(freq=5, octaves=8, gain=0.66, seed=2)
keep = (shells + 0.6 * (some - 0.5) - tile_random(f.id, seed=3).value).smoothstep(0, 0.02)
d    = fine_detail(size=0.02, specks=0.55, pits=0.3, seed=4)
mud  = palette(colors=[(0, "#b7a588"), (0.5, "#cbbb9f"), (0.8, "#a8977a"), (1, "#d9cdb5")], size=0.08, seed=5) * (0.5 + d.tone)
pale = mix("#e6dcc6", "#c9b694", d.tint)
material(relief=0.003, tile_size=0.8, base=surface(albedo=mix(mix(mix(mud, "#8b7758", f.body * keep * 0.55), pale, f.arc * keep), "#6b5a42", f.core * keep * 0.7),
    roughness=0.68 + 0.14 * d.tone - 0.12 * f.arc, height=0.6 + 0.16 * d.height + 0.06 * f.arc * keep - 0.3 * f.core * keep))
