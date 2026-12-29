# Salt efflorescence, 25 cm across: silky white salt hairs sprouting in starbursts and fluffy mats from damp brown earth
@pixel(units=6, out="h")
def spray(x, y):
    h = 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 6, gy % 6
            dx = x - gx - 0.5 - 0.9 * (rnd(a, b, 93) - 0.5)
            dy = y - gy - 0.5 - 0.9 * (rnd(a, b, 94) - 0.5)
            q, w = rnd(a, b, 95), rnd(a, b, 96)
            t = 0.0 + 6.283 * (rnd(a, b, 97) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 6
            rad = 0.3 + 0.45 * q
            cu, sv = u / (r + 0.001), v / (r + 0.001)
            ray = noise(cu * 2 + 3 * a, sv * 2 + 5 * b, 0.085, 0.085, 91)
            len_ = rad * (0.62 + 0.38 * noise(cu * 2 + 7 * a, sv * 2 + 3 * b, 0.2, 0.2, 92))
            z = smoothstep(ray + 0.25, 0.1, 0.55) * smoothstep(r, len_, len_ * 0.55)
            z = max(z, smoothstep(r, rad * 0.22, 0.02))
            if w > 0.2:
                h = max(h, z * (0.4 + 0.6 * smoothstep(r, rad, 0)))
    return h
bloom = 0.5        # white fluff between the sprays
s    = spray()
fz   = fbm(freq=60, octaves=6, gain=0.85, seed=101)
soft = fbm(freq=5, octaves=8, gain=0.68, seed=102)
g    = rocks(size=0.03, smallest=0.005, large=0.12, amount=0.95, chunky=0.6, rough=0.8, rounding=0.5, seed=103)
d    = fine_detail(id=g.id, size=0.02, specks=0.4, pits=0.4, seed=104)
mat  = (soft - 0.68 + 0.35 * bloom).smoothstep(0, 0.12) * fz.smoothstep(0.35, 0.6)
wh   = max(s.h.smoothstep(0, 0.35), mat * 0.85)
soil = palette(id=g.id, colors=[(0, "#6a4f3b"), (0.5, "#7e6049"), (1, "#553d2d")], size=0.1, seed=105) * (0.5 + d.tone)
material(relief=0.06, tile_size=0.25, base=surface(albedo=mix(soil, mix("#d8d4cc", "#f0eee8", fz), wh), roughness=0.9 - 0.2 * wh, height=0.45 * g.height + 0.5 * s.h + 0.22 * mat * fz + 0.03 * d.height))
