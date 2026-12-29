# Wire nails, 16 cm across: loose steel nails thrown in a heap, flat checkered heads, ground points, a few gone rusty
rusty = 0.25       # share of rusty nails
@pixel(units=6, out="height id head")
def form(x, y):
    best, me, hd = 0, 0, 0
    for lay in range(2):
        for k in range(5):
            for n in range(5):
                i, j = floor(x) + n - 2, floor(y) + k - 2
                c = (i + 6) % 6 + 6 * ((j + 6) % 6) + 40 * lay
                a = 6.2832 * rnd(c, 1, 463)
                dx, dy = x - i - rnd(c, 2, 470), y - j - rnd(c, 3, 477)
                u, v = dx * cos(a) + dy * sin(a), dy * cos(a) - dx * sin(a)
                L = 1.35
                base = 0.15 + 0.6 * rnd(c, 4, 484) + 0.12 * u * (rnd(c, 5, 491) - 0.5)
                w = 0.075 * smoothstep(L - u, 0, 0.28)
                if u > -L and u < L and abs(v) < w:
                    z = base + 0.16 * sqrt(1 - (v / w) ** 2) * w / 0.075
                    if z > best:
                        best, me, hd = z, 1 + c, 0
                e = box(u + L, v, 0.035, 0.17, 0.02)
                if e < 0:
                    z = base + 0.2 + 0.1 * sqrt(max(1 - (v / 0.18) ** 2, 0))
                    if z > best:
                        best, me, hd = z, 1 + c, 1
    return best, me, hd
m    = form()
r, s = tile_random(m.id, seed=498).value, tile_random(m.id, seed=505).value
d    = fine_detail(id=m.id, size=0.02, specks=0.3, pits=0.25, seed=512)
soft = fbm(freq=16, octaves=6, gain=0.7, seed=519)
red  = ((rusty - r + 0.25 * (soft - 0.5)) * 4).clamp().threshold(0.3)
on   = m.height.threshold(0.05)
material(relief=0.14, tile_size=0.16, base=surface(albedo=mix("#2a2622", mix(mix("#a1a4a6", "#dadcdc", 0.5 * s + 0.4 * d.tone + 0.1 * m.head), mix("#6a3e27", "#a56a40", d.tone), red), on), metallic=on * (1 - red), roughness=mix(0.9, 0.26 + 0.14 * d.tone + 0.45 * red, on), height=m.height))
