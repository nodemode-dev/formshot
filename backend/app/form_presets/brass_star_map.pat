# Brass star chart, 60 cm across: engraved sky map with crossing arcs, dotted paths, stars of many points joined by lines, browned cuts in polished brass
brown = 0.8        # darkness of the engraving
@pixel(units=6, out="ink star")
def chart(x, y):
    d = 9
    px, py = x / 3 - floor(x / 3) - 0.5, y / 3 - floor(y / 3) - 0.5
    k = floor(x / 3) % 2 + 2 * (floor(y / 3) % 2)
    r, a = hypot(px, py) * 3, atan2(py, px)
    for w in range(3):
        d = min(d, abs(r - 0.55 - 0.42 * w) + 0.004 * w)
    f = a / 6.2832 * 72
    d = min(d, max(abs(f - round(f)) * 0.0873 * r, abs(r - 1.43) - 0.05))
    d = min(d, abs(r - 1.48))
    f = a / 6.2832 * 12
    d = min(d, max(abs(f - round(f)) * 0.5236 * r, max(r - 1.38, 0.55 - r)))
    c = hypot(px * 3 - 0.35, py * 3 + 0.2)
    f = atan2(py * 3 + 0.2, px * 3 - 0.35) / 6.2832 * 40
    d = min(d, max(abs(c - 0.95), (abs(f - round(f)) - 0.26) * 0.12))
    st = 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 6, j % 6
            qx, qy = i + 0.2 + 0.6 * rnd(u, v, 1131), j + 0.2 + 0.6 * rnd(u, v, 1132)
            u2 = (i + 1) % 6
            tx, ty = i + 1.2 + 0.6 * rnd(u2, v, 1131), j + 0.2 + 0.6 * rnd(u2, v, 1132)
            if rnd(u, v, 1133) > 0.45:
                e, t = line(x, y, qx, qy, tx, ty)
                d = min(d, e + 0.004)
            sz = 0.06 + 0.12 * rnd(u, v, 1134) ** 2
            p, s = hypot(x - qx, y - qy), atan2(y - qy, x - qx)
            n_ = 4 + floor(4 * rnd(u, v, 1135))
            st = max(st, smoothstep(p, sz * (0.62 + 0.38 * cos(n_ * s)), sz * (0.5 + 0.38 * cos(n_ * s))))
    return smoothstep(d, 0.026, 0.012), st
s    = chart()
br   = aniso_noise(scale=(6, 220), octaves=4, gain=0.75, seed=1136)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=1137)
fine = fbm(freq=70, octaves=3, gain=0.8, seed=1138)
sc   = scratches(count=160, length=(0.02, 0.2), width=0.0008, angle_spread=360, seed=1139)
cutm = s.ink * (1 - s.star)
brass = mix("#c99a4c", "#ecca80", (0.4 * br + 0.5 * soft + 0.1 * fine)) * (1 - 0.12 * sc)
brass = mix(brass, "#f0dba4", s.star * 0.8)
material(relief=0.0022, tile_size=0.6, base=surface(albedo=mix(brass, "#7f5c38", cutm * brown), roughness=0.2 + 0.14 * br + 0.16 * soft.smoothstep(0.5, 0.75) + 0.3 * cutm, height=0.6 + 0.05 * br - 0.35 * cutm + 0.22 * s.star - 0.05 * sc, metallic=1 - 0 * soft))
