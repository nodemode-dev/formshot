# Green porphyry, 12 cm across: dark sea-green ground with pale green feldspars grown together in crosses, stars and bundles

bundles = 0.75     # how many bundles there are
@pixel(units=8, out="on id arm")
def star(x, y):
    top, who, ar = -1, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 16) % 8, (j + 16) % 8
            me = 1 + u + 8 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 810) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 811) - 0.5)
            an = 6.2832 * rnd(u, v, 812)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            pr = rnd(u, v, 801)
            cnt = 1 + floor(3.2 * rnd(u, v, 802))
            for q in range(4):
                if q < cnt:
                    a = q * (0.7 + 0.9 * rnd(u, v, 803)) + 0.25 * rnd(u * 5 + q, v, 804)
                    cx, cy = 0.1 * (rnd(u + 9 * q, v, 805) - 0.5), 0.12 * (rnd(u, v + 9 * q, 806) - 0.5)
                    ex, ey = (qx - cx) * cos(a) + (qy - cy) * sin(a), (qy - cy) * cos(a) - (qx - cx) * sin(a)
                    e = box(ex, ey, 0.16 + 0.3 * rnd(u, v * 3 + q, 807), 0.05 + 0.06 * rnd(u * 3 + q, v, 808)) + 0.02 * fbm(x, y, 0.1, 0.1, 809, 3)
                    if e < 0 and pr + 0.1 * q > top:
                        top, who, ar = pr + 0.1 * q, me + 64 * q, ey * 9
    return (1 if who > 0 else 0), who, ar
s = star()
own = tile_random(s.id, seed=814).value
on = s.on * (bundles + 0.05 > tile_random(s.id, seed=815).value)
cloud = fbm(freq=7, octaves=7, gain=0.65, seed=816)
d = fine_detail(size=0.02, specks=0.4, pits=0.05, seed=817)
grit = worley(scale=120, bend=0.5, seed=818)
bed = mix("#1f3a30", "#34594a", 0.6 * cloud + 0.4 * tile_random(grit.id, seed=819).value)
pale = mix("#9dbb95", "#cddcb8", own) * (0.86 + 0.2 * s.arm)
stone = mix(bed, pale, on) * (0.62 + 0.76 * d.tone)
material(relief=0.0004, tile_size=0.12, base=surface(albedo=stone, roughness=0.1 + 0.1 * d.tone, height=0.5 + 0.1 * d.height + 0.03 * on))
