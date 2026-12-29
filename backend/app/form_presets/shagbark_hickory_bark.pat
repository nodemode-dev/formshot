# Shagbark hickory, 1 m across: long flat grey plates hanging on by their middles, both ends curving away from the trunk

shaggy = 0.6       # how far the ends stand out
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id lift c")
def plates(x, y):
    best, me, li, cc = 0.06, 0, 0, 0
    for lay in range(2):
        px = x + 0.12 * fbm(x, y, 1.2, 2, 741 + lay, 4) + 0.47 * lay
        for m in range(3):
            i = floor(px) + m - 1
            a = (i + 12) % 6
            q = (y + 6 * rnd(a, lay, 742)) / 3
            for n in range(2):
                j = floor(q) + n - 0
                b = (j + 8) % 2
                s = 743 + 10 * lay
                c = (px - i - 0.5 - 0.2 * (rnd(a, b, s) - 0.5)) / (0.36 + 0.2 * rnd(a, b, s + 1))
                t = (q - j + 0.05 * fbm(x, y, 0.3, 0.6, s + 5, 4) - 0.12 * (rnd(a, b, s + 2) - 0.5)) * 2 * (0.95 + 0.2 * rnd(a, b, s + 3))
                if abs(c) < 1 and abs(t) < 1:
                    z = 0.14 + 0.2 * lay + 0.12 * rnd(a, b, s + 4) + 0.36 * shaggy * abs(t) ** 3.5 + 0.03 * c * (rnd(a, b, s + 6) - 0.5)
                    if z > best:
                        best, me, li, cc = z, 1 + a + 6 * b + 12 * lay, abs(t), c
    return best, me, li, cc
s    = plates()
r    = tile_random(s.id, seed=764).value
fib  = aniso_noise(scale=(130, 5), octaves=5, gain=0.74, seed=765)
cr   = scratches(count=160, length=(0.05, 0.25), width=0.003, angle=90, angle_spread=8, rough=0.8, seed=766)
d    = fine_detail(id=s.id, size=0.02, specks=0.35, pits=0.3, cracks=0.5, seed=767)
col  = ramp(0.6 * r + 0.4 * fib, [(0, "#756b60"), (0.5, "#978d80"), (1, "#b0a697")]) * (0.5 + 0.8 * d.tone)
col  = mix(mix(col, "#a98f73", s.lift.smoothstep(0.75, 1) * 0.5), "#4a4038", cr * 0.6)
on   = s.h.smoothstep(0.08, 0.16)
material(relief=0.09 * (0.5 + depth), tile_size=1.0, base=surface(albedo=mix("#2c241d", col, on), roughness=0.88, height=s.h + 0.05 * fib - 0.03 * cr + 0.02 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
