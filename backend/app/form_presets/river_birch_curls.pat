# River birch bark, 35 cm across: shaggy salmon and cream bark coming off in hundreds of small papery curls rolled at the ends

curl = 0.7         # how far the curls stand out
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=8, out="h id roll")
def rollup(x, y):
    best, me, ro = 0.1, 0, 0
    for lay in range(3):
        px, py = x + 0.41 * lay, y + 0.37 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px * 0.75) + m - 1, floor(py) + n - 1
                a, b = (i + 6) % 6, (j + 8) % 8
                s = 641 + 10 * lay
                dx = px / 1.0 * 0.75 - i - 0.2 - 0.6 * rnd(a, b, s)
                dy = py - j - 0.2 - 0.6 * rnd(a, b, s + 1)
                dy += 0.12 * noise(x, y, 0.8, 0.5, s + 2)
                w, t = 0.45 + 0.45 * rnd(a, b, s + 3), 0.3 + 0.5 * rnd(a, b, s + 4)
                e = 1 - abs(dx + 0.05 * fbm(x, y, 0.2, 0.2, 7, 3)) / w
                q = (dy + 0.5 * t) / t
                if e > 0 and q > 0 and q < 1:
                    side = 1 if rnd(a, b, s + 5) < 0.6 else 0
                    qq = q if side > 0 else 1 - q
                    z = 0.12 + 0.2 * lay + 0.1 * rnd(a, b, s + 6) + 0.3 * curl * qq ** 3 * min(1, 4 * e)
                    if z > best:
                        best, me, ro = z, 1 + a + 6 * b + 48 * lay, smoothstep(qq, 0.8, 0.95)
    return best, me, ro
c    = rollup()
r    = tile_random(c.id, seed=651).value
fib  = aniso_noise(scale=(6, 200), octaves=5, gain=0.75, seed=652)
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, cracks=0.3, seed=653)
col  = ramp(r, [(0, "#a46f55"), (0.3, "#c9977a"), (0.55, "#ddbda0"), (0.8, "#e8d8c4"), (1, "#8c7a6c")]) * (0.6 + 0.35 * fib + 0.45 * d.tone)
col  = mix(col, "#b67552", c.roll * 0.7)
material(relief=0.035 * (0.5 + depth), tile_size=0.35, base=surface(albedo=mix("#5e4336", col, c.h.smoothstep(0.1, 0.2)), roughness=0.75, height=c.h + 0.05 * fib + 0.02 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
