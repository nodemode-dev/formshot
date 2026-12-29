# Reed screen, 80 cm across: upright hollow reeds with nodes and dry leaf sheaths, bound with rows of thin wire, garden privacy screen
sheaths = 0.45     # dry leaves still on the stems
@pixel(units=64, out="height id node sheath wire")
def reeds(x, y):
    best, me, no_, sh, wi = 0, 0, 0, 0, 0
    for n in range(3):
        i = floor(x) + n - 1
        u = i % 64
        lean = 0.5 * sin(6.2832 * y / 64 + 6.28 * rnd(u, 1, 971)) * rnd(u, 2, 972) + 0.6 * (rnd(u, 3, 973) - 0.5)
        w = 0.42 + 0.3 * rnd(u, 4, 974)
        d = (x - i - 0.5 - lean) / w
        if abs(d) < 1:
            z = 0.25 + 0.35 * sqrt(1 - d * d) + 0.35 * rnd(u, 5, 975)
            p = (y + 64 * rnd(u, 6, 976)) % 21.3333
            nod = smoothstep(abs(p - 10), 0.55, 0.1)
            leaf_ = 1 if p > 10 and p < 10 + 9 * rnd(u, 7, 977) and rnd(u, floor(((y + 64 * rnd(u, 6, 976)) % 64) / 21.3333), 978) < sheaths else 0
            z = z + 0.05 * nod + 0.06 * leaf_
            if z > best:
                best, me, no_, sh = z, 1 + u, nod, leaf_
    for n in range(2):
        t = abs(y - 16 - 32 * n - 0.35 * sin(3.14159 * x) * 1.0)
        if t < 0.22:
            best, wi = max(best, 0.6) + 0.12 * sqrt(1 - (t / 0.22) ** 2), 1
    return best, me, no_, sh, wi
k    = reeds()
r    = tile_random(k.id, seed=979).value
d    = fine_detail(id=k.id, size=0.03, specks=0.35, pits=0.2, cracks=0.2, seed=981)
fib  = aniso_noise(scale=(400, 6), octaves=4, gain=0.8, seed=982)
stem = mix("#a88a50", "#dcc48a", (0.6 * r + 0.4 * fib).clamp())
stem = mix(mix(stem, "#6f5632", 0.75 * k.node), "#8f8468" * (0.6 + 0.7 * fib), 0.8 * k.sheath) * (0.5 + 0.9 * d.tone) * (0.3 + 0.7 * k.height.smoothstep(0.1, 0.75))
material(relief=0.03, tile_size=0.8, base=surface(albedo=mix(mix(stem, "#231c13", k.id == 0), "#8b8a86" * (0.7 + 0.4 * d.tone), k.wire), roughness=0.55 + 0.25 * d.tone + 0.15 * k.sheath - 0.1 * k.wire, height=k.height + 0.02 * fib))
