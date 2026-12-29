# Dragon hide, keeled, 50 cm across: kite-shaped scales with a raised keel down each, bronze green rows with blackened tips and old scars
keel = 0.6         # height of the keels
@pixel(units=8, out="height id a t")
def hide(x, y):
    best, me, aa, tt = 0, 0, 0, 0
    for k in range(4):
        j = floor(y * 1.5) + k - 3
        jj = j % 12
        for m in range(3):
            i = floor(x - 0.5 * (jj % 2)) + m - 1
            ii = i % 8
            a = x - i - 0.5 - 0.5 * (jj % 2) - 0.08 * (rnd(ii, jj, 901) - 0.5)
            t = (y * 1.5 - j) / (2.4 + 0.3 * rnd(ii, jj, 902))
            w = 0.58 * min(t / 0.5 * 1.1 + 0.25, (1 - t) / 0.5)
            if t > 0 and abs(a) < w and t < 1:
                q = abs(a) / max(w, 0.01)
                hh = 0.1 + 0.5 * t + 0.1 * rnd(ii, jj, 903) + 0.12 * (1 - q) + 0.2 * keel * smoothstep(abs(a), 0.09, 0.0) * smoothstep(t, 0.1, 0.4)
                if hh > best:
                    best, me, aa, tt = hh, 1 + ii + 8 * jj, a / max(w, 0.05), t
    return best, me, aa, tt
s    = hide()
r    = tile_random(s.id, seed=904).value
d    = fine_detail(id=s.id, size=0.02, specks=0.35, pits=0.3, seed=905)
gro  = aniso_noise(scale=(90, 14), octaves=4, gain=0.6, seed=906)
zone = fbm(freq=3, octaves=5, seed=907)
sc   = scratches(count=22, length=(0.06, 0.25), width=0.006, angle_spread=60, angle=40, breakup=0.4, seed=908)
col  = ramp((0.45 * r + 0.8 * (zone - 0.5) + 0.3), [(0, "#31503f"), (0.35, "#4f7048"), (0.65, "#7a7d42"), (1, "#a3853f")]) * (0.65 + 0.6 * d.tone)
col  = mix(col, "#2a2a26", (s.t + 0.3 * (gro - 0.5)).smoothstep(0.78, 0.95) * 0.8)
col  = mix(col, "#c9b872", (0.12 - abs(s.a)).smoothstep(0, 0.1) * keel * 0.55)
col  = mix(col, "#a08a78", sc.smoothstep(0.2, 0.5) * 0.6)
material(relief=0.06, tile_size=0.5, base=surface(albedo=mix("#23241f", col, s.height.smoothstep(0.05, 0.2)), roughness=0.42 + 0.2 * d.tone - 0.1 * r, height=s.height + 0.03 * d.height + 0.03 * gro - 0.08 * sc))
