# Golden barrel cactus, 60 cm across: round cacti seen from above, sharp green ribs under a cage of yellow spines, white wool in the crown
wool = 0.5         # wool in the crown
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=2, out="h id vein rb wool2")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rb = 0
    q_wool2 = 0
    crown = 0
    for lay in range(1):
        s = 5941 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 8) % 2, (j + 8) % 2
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.35 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.35 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.82 + 0.28 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        nr = 26
                        k = th * nr / 6.2832
                        kk = round(k)
                        g = (k - kk)
                        lat = asin(clamp(q, 0, 0.999))
                        rb = 1 - abs(g) * 2
                        t = lat * 7.5 + 0.5 * (kk % 2)
                        jj = round(t)
                        ax, ay = (t - jj) / 7.5 * cos(lat) + 0.0001, g * 6.2832 / nr * q
                        ar = hypot(ax, ay)
                        t8 = atan2(ay, ax) * 8 / 6.2832 + rnd(kk + 40, jj + 9 * a + 30 * b, 5945)
                        sp = smoothstep(abs(t8 - round(t8)) * 0.785 * ar, 0.011, 0.004) * smoothstep(ar, 0.15, 0.12)
                        t9 = atan2(ay, ax) * 5 / 6.2832 + rnd(kk + 40, jj + 9 * a + 30 * b, 5946)
                        sp = max(sp, 0.8 * smoothstep(abs(t9 - round(t9)) * 1.2566 * ar, 0.012, 0.004) * smoothstep(ar, 0.12, 0.1))
                        sp = sp * smoothstep(q, 0.16, 0.24)
                        ds = sqrt(max(1 - q * q, 0))
                        e = 1 - q
                        crown = smoothstep(q, 0.24 + 0.14 * wool, 0.1 + 0.12 * wool)
                        w = sp
                        zz = 0.95 * ds + 0.09 * rb * smoothstep(q, 0.1, 0.4) + 0.075 * sp - 0.05 * crown
                        if e > 0:
                            z = 0.1 + 0.05 * lay + 0.7 * 0.05 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 2 * b + 4 * lay, w
                                q_rb = rb
                                q_wool2 = crown
    return best, me, ve, q_rb, q_wool2
gr   = rocks(size=0.03, smallest=0.004, seed=5955)
fz   = fbm(freq=90, octaves=4, gain=0.8, seed=5956)
f    = foliage()
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5963)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#2f5230", "#6f9a55", f.rb), mix("#d8c78f", "#efe8cf", fz), f.wool2)
col  = mix(col, "#ecc84f", f.vein * 0.95) * (0.45 + 0.6 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#8a7a60", "#c2b294", tile_random(gr.id, seed=5958).value) * (0.5 + 0.7 * d.tone), col, on), roughness=mix(0.92, 0.5, on), height=mix(0.12 * gr.height, f.h + 0.02 * d.height, on))
material(relief=0.22 * (0.5 + depth), tile_size=0.6, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
