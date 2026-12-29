# Amethyst druse, 12 cm across: a bed of violet quartz points seen from above, six sloping faces each, deep purple at the tips and pale below

purple = 0.65      # depth of the violet
@pixel(units=8, out="high id face s")
def tips(x, y):
    best, who, fc, ss = -9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 16) % 8, (j + 16) % 8
            me = 1 + u + 8 * v
            px, py = x - i - 0.5 - 0.9 * (rnd(u, v, 3266) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, 3267) - 0.5)
            an = 6.2832 * rnd(u, v, 3268)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r0 = 0.45 + 0.5 * rnd(u, v, 3261)
            tx, ty = 0.4 * (rnd(u, v, 3262) - 0.5), 0.4 * (rnd(u, v, 3263) - 0.5)
            top, k = -9, 0
            for q in range(6):
                a = 1.0472 * q
                c = qx * cos(a) + qy * sin(a) + 0.09 * r0 * (rnd(q, me, 3264) - 0.5) * 2
                if c > top:
                    top, k = c, q
            z = (0.55 + 0.45 * rnd(u, v, 3265)) * r0 - top * (1.15 + 0.2 * tx) + tx * qx + ty * qy
            if z > best:
                best, who, fc, ss = z, me, k, top / r0
    return best, who, fc, ss
t = tips()
own = tile_random(t.id, seed=3271).value
@pixel(units=8, out="v")
def facet(x, y, who, fc):
    return rnd(who, fc, 3272)
f = facet(t.id, t.face)
d = fine_detail(size=0.03, specks=0.15, pits=0.02, seed=3273)
flaw = fbm(freq=9, octaves=7, gain=0.62, seed=3274)
tone = 0.55 * t.high + 0.35 * f + 0.25 * (flaw - 0.5) + 0.12 * own
deep = ramp(tone, [(0.05, "#d9cfe2"), (0.25, "#a98cc8"), (0.45, "#7a52a8"), (0.68, "#53308a"), (0.9, "#8a63c0")])
stone = mix(mix("#b8b0be", "#ece8ee", tone), deep, 0.25 + 0.85 * purple) * (0.86 + 0.28 * d.tone)
material(relief=0.08, tile_size=0.12, base=surface(albedo=stone, roughness=0.06 + 0.06 * flaw, height=0.2 + t.high + 0.01 * d.height))
