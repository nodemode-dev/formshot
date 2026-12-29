# Pillow lava, 3 m across: bulging dark lobes that froze under water, cracked glassy rinds, pale fill squeezed between
@pixel(units=4, out="h id rad crk")
def pil(x, y):
    h, id, rad, crk = 0, 0, 1, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.75 * (rnd(a, b, 55) - 0.5)
            dy = y - gy - 0.5 - 0.75 * (rnd(a, b, 56) - 0.5)
            q, w = rnd(a, b, 57), rnd(a, b, 58)
            t = 0.0 + 1.6 * (rnd(a, b, 59) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            A, B = 0.5 + 0.28 * q, 0.38 + 0.18 * w
            e = hypot(u / A, v / B) + 0.05 * noise(x, y, 0.5, 0.5, 51)
            if e < 1.1:
                z = sqrt(max(0, 1 - e * e * 0.82)) * 0.8 + 0.4 * rnd(a, b, 52)
                if e > 1:
                    z -= (e - 1) * 4
                if z > h:
                    h, id, rad = z, me, e
                    crk = max(smoothstep(abs(noise(u / A * 1.3 + 3 * a, v / B * 1.3 + 3 * b, 0.55, 0.55, 53)), 0.05, 0.0), 0.7 * smoothstep(abs(noise(u / A * 2 + 5 * a, v / B * 2, 0.4, 0.4, 54)), 0.04, 0))
    return h, id, rad, crk
rind = 0.5         # glassy crust left on the pillows
s    = pil()
r    = tile_random(s.id, seed=61).value
d    = fine_detail(id=s.id, size=0.03, specks=0.4, pits=0.6, cracks=0.3, seed=62)
g    = rocks(size=0.035, smallest=0.005, large=0.3, amount=1, chunky=0.6, rough=0.5, seed=63)
gq   = tile_random(g.id, seed=64).value
wr   = warp(aniso_noise(scale=(8, 40), octaves=4, gain=0.6, seed=65), amount=0.06, freq=4, octaves=2, seed=66)
p    = peel_off(s.h, id=s.id, amount=0.75 - 0.6 * rind, size=0.1, seed=67)
on   = (s.h - 0.42).smoothstep(0, 0.05)
gls  = mix("#2c3033", "#45484a", d.tone) * (0.9 + 0.2 * r)
bod  = mix("#5b5a55", "#77705f", d.tint) * (0.55 + 0.85 * d.tone)
st   = mix(mix(gls, bod, p.gone), "#8e8264", s.crk * 0.5)
fill = ramp(gq, ["#8e9079", "#b0a88c", "#6d7260"]) * (0.6 + 0.5 * g.height)
h    = mix(0.3 + 0.16 * g.height, s.h - 0.09 * s.crk + 0.03 * wr + 0.02 * p.height, on)
material(relief=0.17, tile_size=3, base=surface(albedo=mix(fill, st, on), roughness=mix(0.92, mix(0.35 + 0.2 * d.tone, 0.85, p.gone), on), height=h + 0.02 * d.height))
