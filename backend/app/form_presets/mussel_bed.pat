# Mussel bed, 25 cm across: blue-black shells wedged side by side, growth rings, pale worn beaks, grit and threads between
worn = 0.5         # worn pale beaks
@pixel(units=6, out="height id g l")
def bed(x, y):
    best, me, gg, ll = 0, 0, 0, 0
    for p in range(2):
        for g in range(9):
            i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
            u, v = i % 6, j % 6
            dx, dy = x - i - 0.5 * p - 0.25 - 0.4 * (rnd(u, v, 2381 + 9 * p) - 0.5), y - j - 0.5 * p - 0.25 - 0.4 * (rnd(u, v, 2382 + 9 * p) - 0.5)
            th = 1.5708 + 1.5 * (rnd(u, v, 2383 + 9 * p) - 0.5) + 3.1416 * (rnd(u, v, 2386 + 9 * p) > 0.6)
            l, a = dx * cos(th) + dy * sin(th), dy * cos(th) - dx * sin(th)
            t = l / 1.3 + 0.5
            if t > 0 and t < 1:
                w = 0.5 * sqrt(sin(3.14159 * t ** 0.62)) * (0.4 + 0.68 * t)
                a = a + 0.1 * sin(3.14159 * t)
                q = abs(a) / max(w, 0.001)
                if q < 1:
                    z = 0.45 * sqrt(1 - q * q) * (0.6 + 0.4 * t) + 0.4 * rnd(u, v, 2384 + 9 * p) + 0.08
                    if z > best:
                        best, me, gg, ll = z, 1 + u + 6 * v + 36 * p, hypot(t * 1.3, a * 1.2), t
    return best, me, gg, ll
m    = bed()
r    = tile_random(m.id, seed=2391).value
grow = 0.5 + 0.5 * sin(m.g * 70)
band = fbm(freq=30, octaves=4, gain=0.7, seed=2392)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=2393)
grit = fine_detail(size=0.012, specks=0.8, pits=0.5, seed=2394)
thr  = scratches(count=500, length=(0.03, 0.09), width=0.0012, angle_spread=180, curve=0.6, seed=2395)
blue = mix(mix("#242a3a", "#4a5a78", 0.25 * grow + 0.35 * band + 0.3 * r), "#5a4640", (r - 0.75).smoothstep(0, 0.1) * 0.6)
blue = mix(blue, "#a9adb4", (0.32 - m.l + 0.2 * (band - 0.5)).smoothstep(0, 0.15) * worn)
sand = mix(mix("#54493a", "#9c8d74", grit.tone), "#c2a86a", thr * 0.7)
on   = m.height.smoothstep(0.03, 0.12)
material(relief=0.13, tile_size=0.25, base=surface(albedo=mix(sand, blue * (0.8 + 0.3 * fine), on), roughness=mix(0.9, 0.24 + 0.2 * band, on), height=m.height + 0.004 * grow * on + 0.05 * grit.height * (1 - on) + 0.04 * thr * (1 - on)))
