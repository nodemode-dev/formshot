# Fan palm leaf, 80 cm across: one palm fan folded like a paper pleat, sharp ridges raying from the stalk and splitting at the ends

split = 0.5        # how deep the ends split
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id fold thread")
def fans(x, y):
    best, me, fo, tr = 0, 0, 0, 0
    for lay in range(2):
        for m in range(3):
            for n in range(3):
                px, py = x * 0.5 + 0.5 * lay, y * 0.5 + 0.47 * lay
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 2) % 2, (j + 2) % 2
                s = 3401 + 10 * lay
                dx, dy = 2 * (px - i - 0.4 - 0.2 * rnd(a, b, s)), 2 * (py - j - 0.4 - 0.2 * rnd(a, b, s + 1))
                r = hypot(dx, dy)
                th = atan2(dy, dx) + 6.2832 * rnd(a, b, s + 2)
                th = th - 6.2832 * round(th / 6.2832)
                k = th * 34 / 6.2832
                g = k - floor(k)
                tri = 1 - abs(2 * g - 1)
                far = 2.15 - 0.25 * rnd(floor(k) + 40, a + 3 * b, s + 3)
                gone = smoothstep(r, far * (1.0 - 0.45 * split), far) * 0.95
                if r < far and tri > gone and abs(th) < 2.75:
                    z = 0.14 + 0.32 * lay + 0.2 * rnd(a, b, s + 4) + 0.17 * tri * smoothstep(r, 0.05, 0.7) * r * 0.6 - 0.05 * r
                    if z > best:
                        best, me, fo = z, 1 + a + 2 * b + 4 * lay, tri
                        tr = smoothstep(abs(sin(k * 40)), 0.5, 0.1)
    return best, me, fo, tr
f    = fans()
r    = tile_random(f.id, seed=3421).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.12, seed=3422)
soft = fbm(freq=5, octaves=5, seed=3423)
col  = mix(mix("#4a7a35", "#7a9f4f", 0.5 * r + 0.5 * soft), "#c2c98a", f.fold.smoothstep(0.85, 1) * 0.55) * (0.62 + 0.3 * f.fold + 0.3 * d.tone + 0.08 * f.thread)
on   = f.h.smoothstep(0.02, 0.1)
material(relief=0.11 * (0.5 + depth), tile_size=0.8, base=surface(albedo=mix("#1c1d13", col, on), roughness=0.38 + 0.14 * d.tone, height=f.h + 0.006 * f.thread), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
