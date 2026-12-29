# Star sand, 1.2 cm across: tiny star-shaped shells with rounded spikes, cream and amber, the famous island sand close up
@pixel(units=6, out="h id mid")
def grain(x, y):
    h, id, mid = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 6, gy % 6
            dx = x - gx - 0.5 - 0.9 * (rnd(a, b, 133) - 0.5)
            dy = y - gy - 0.5 - 0.9 * (rnd(a, b, 134) - 0.5)
            q, w = rnd(a, b, 135), rnd(a, b, 136)
            t = 0.0 + 6.283 * (rnd(a, b, 137) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 6
            n = 5 + floor(2.4 * w)
            sc = 0.42 + 0.28 * q
            th = atan2(v, u) / 6.2832 * n
            k = abs(th - floor(th) - 0.5) * 2
            ln = 0.75 + 0.25 * noise(floor(th) % n + 0.5, me, 0.7, 0.7, 131)
            arm = sc * ln
            ac = r * (1 - k) * 3.14 / n
            wd = 0.105 * sc / 0.5 * smoothstep(r, arm * 1.03, arm * 0.35)
            z = 0
            if r < arm and ac < wd:
                z = sqrt(1 - (ac / wd) ** 2) * wd * 2.6
            c = r / (sc * 0.42)
            if c < 1:
                z = max(z, sqrt(1 - c * c) * sc * 0.62)
            if z > 0:
                z += 0.42 * rnd(a, b, 132)
                if z > h:
                    h, id, mid = z, me, c
    return h, id, mid
s    = grain()
amber = 0.4        # share of amber ones
r, k = tile_random(s.id, seed=141).value, tile_random(s.id, seed=142).value
pore = worley(scale=100, bend=0.2, seed=143)
d    = fine_detail(id=s.id, size=0.03, specks=0.3, pits=0.5, seed=144)
g    = rocks(size=0.05, smallest=0.012, large=0.6, amount=1, chunky=0.8, rough=0.2, rounding=0.9, seed=145)
q    = tile_random(g.id, seed=146).value
on   = s.h.smoothstep(0.01, 0.06)
sh   = mix(ramp(r, ["#e6d8c0", "#efe8da", "#d9c6a6"]), ramp(r, ["#c08a4e", "#b0763c", "#d2a166"]), (amber - k).smoothstep(0, 0.05))
sh   = sh * (0.7 + 0.35 * d.tone + 0.12 * pore.f1.smoothstep(0.2, 0.7))
bed  = ramp(q, ["#d8cbb4", "#b9a586", "#ece6da", "#a58b66"]) * (0.45 + 0.5 * g.height)
material(relief=0.09, tile_size=0.012, base=surface(albedo=mix(bed, sh, on), roughness=0.5 - 0.15 * k, height=max(0.4 * g.height, on * (0.3 + s.h)) - 0.012 * (0.3 - pore.f1).smoothstep(0, 0.3) * on))
