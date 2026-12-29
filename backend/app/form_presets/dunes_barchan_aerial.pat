# Barchan dunes, 700 m across: crescent sand dunes with horns downwind, marching over a dark gravel plain, from the air
@pixel(units=4, out="h lee")
def dune(x, y):
    h, lee = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.55 * (rnd(a, b, 63) - 0.5)
            dy = y - gy - 0.5 - 0.55 * (rnd(a, b, 64) - 0.5)
            q, w = rnd(a, b, 65), rnd(a, b, 66)
            t = 0.0 + 6.283 * (rnd(a, b, 67) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            s = 0.3 + 0.36 * q * q
            U, V = dx / s, dy / s + 0.12 * (w - 0.5) * dx / s
            U += 0.09 * noise(x, y, 0.5, 0.5, 61)
            c = 0.05 + 0.75 * V * V
            e = hypot((U - 0.15 - 0.55 * V * V) / 1.12, V / 1.02)
            if e < 1 and w > 0.12:
                z = (1 - e * e) ** 0.9 * 1.15 * smoothstep(U - c, 0.2 * (1.05 - abs(V)), 0)
                if z * s > h:
                    h, lee = z * s, smoothstep(U - c, 0, 0.03)
    return h, lee
wind = 0.5         # sand streaks between the dunes
b    = dune()
on   = b.h.smoothstep(0.004, 0.03)
rip  = warp(waves(shape="saw", freq=(47, 6)), amount=0.03, freq=6, octaves=3, seed=71)
stre = aniso_noise(scale=(3, 40), octaves=5, gain=0.6, seed=72)
sand = fbm(freq=100, octaves=5, gain=0.95, seed=73)
d    = fine_detail(size=0.012, specks=0.6, pits=0.3, seed=74)
flat_ = palette(colors=[(0, "#6f5d4d"), (0.5, "#83705d"), (1, "#5d4f44")], size=0.2, speckle=0.5, seed=75) * (0.55 + 0.9 * d.tone)
flat_ = mix(flat_, "#c39a68", (stre - 0.72 + 0.35 * wind).smoothstep(0, 0.2) * 0.8)
dn   = mix("#d9b27c", "#c99c62", b.lee) * (0.72 + 0.4 * sand + 0.12 * rip * (1 - b.lee))
material(relief=0.08, tile_size=700, base=surface(albedo=mix(flat_, dn, on), roughness=0.93, height=b.h + 0.008 * rip * on * (1 - b.lee) + 0.01 * d.height * (1 - on)))
