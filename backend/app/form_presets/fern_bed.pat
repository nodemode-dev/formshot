# Fern bed, 80 cm across: arching fronds with paired leaflets, fresh green over deep shade
lush = 0.6         # how thickly the fronds grow
@pixel(units=7, out="h id rib")
def fern(x, y):
    best, me, rr = 0, 0, 0
    for lay in range(3):
        for m in range(5):
            for n in range(5):
                i, j = floor(x) + m - 2, floor(y) + n - 2
                a, b = (i + 14) % 7, (j + 14) % 7
                if rnd(a, b, 4 + 9 * lay) < 0.35 + 0.65 * lush:
                    t = 6.2832 * rnd(a, b, 3 + 9 * lay)
                    dx, dy = x - i - rnd(a, b, 1 + 9 * lay), y - j - rnd(a, b, 2 + 9 * lay)
                    u = (dx * cos(t) + dy * sin(t)) / 1.35
                    v = dy * cos(t) - dx * sin(t) + 0.25 * u * u
                    if abs(u) < 1:
                        q = (u + 1) / 2
                        w = 0.46 * (1 - q) ** 0.8 * smoothstep(q, 0, 0.08)
                        s = (q - 0.09 * abs(v) / 0.46) * 22
                        leafy = 0.42 * (1 - (abs(v) / max(w, 0.01)) ** 2) - abs(s - round(s))
                        if (abs(v) < w and leafy > 0) or abs(v) < 0.014:
                            z = 0.25 * lay + 0.2 * rnd(a, b, 5 + 9 * lay) + 0.15
                            if z > best:
                                best, me, rr = z, 1 + a + 7 * b + 49 * lay, smoothstep(abs(v), 0.02, 0.008)
    return best, me, rr
f    = fern()
r    = tile_random(f.id, seed=2).value
soft = fbm(freq=10, octaves=6, gain=0.64, seed=3)
on   = f.h.smoothstep(0.05, 0.1)
leaf = ramp((0.7 * r + 0.3 * soft).clamp(), [(0.1, "#2c5423"), (0.5, "#47792f"), (0.9, "#86a950")])
leaf = mix(leaf, "#7d6a3a", f.rib * 0.6) * (0.5 + 0.6 * f.h)
material(relief=0.028, tile_size=0.8, base=surface(albedo=mix(mix("#241f16", "#3b3a22", soft), leaf, on), roughness=mix(0.92, 0.62, on), height=0.15 * soft + 0.85 * f.h))
