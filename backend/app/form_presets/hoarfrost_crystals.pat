# Hoarfrost, 8 cm across: upright glassy blades and ribbed fans of frost grown overnight on a dark twig-coloured ground
@pixel(units=8, out="h id line_")
def fan(x, y):
    h, id, line_ = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 8, gy % 8
            dx = x - gx - 0.5 - 0.85 * (rnd(a, b, 165) - 0.5)
            dy = y - gy - 0.5 - 0.85 * (rnd(a, b, 166) - 0.5)
            q, w = rnd(a, b, 167), rnd(a, b, 168)
            t = 0.0 + 6.283 * (rnd(a, b, 169) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 8
            for m in range(2):
                t2 = t + 2.1 * m + 0.8 * rnd(a, b + 9 * m, 161)
                L = 0.62 + 0.42 * rnd(a + 9 * m, b, 162)
                U, V = dx * cos(t2) + dy * sin(t2) + 0.12, dy * cos(t2) - dx * sin(t2)
                s = U / L
                if s > 0 and s < 1:
                    wd = 0.34 * L * smoothstep(s, 0, 0.55) * smoothstep(s, 1.0, 0.8) + 0.01
                    c = V / wd
                    if abs(c) < 1:
                        rib = (s * 7 - 1.6 * abs(c))
                        rb = rib - floor(rib)
                        z = 0.2 + 0.5 * s + 0.16 * c * (1 if rnd(a, b + m, 163) > 0.5 else -1) + 0.1 * rb + 0.1 * smoothstep(abs(c), 0.1, 0) + 0.2 * rnd(a + m, b, 164)
                        if z > h:
                            h, id, line_ = z, me + 60 * m, max(smoothstep(rb, 0.8, 1), max(smoothstep(abs(c), 0.12, 0.02), smoothstep(abs(c), 0.82, 0.98)))
    return h, id, line_
thick_ = 0.5       # small crystals on the ground
f    = fan()
r    = tile_random(f.id, seed=171).value
g    = fbm(freq=8, octaves=7, gain=0.68, seed=172)
fz   = scatter(count=int(400 + 2600 * thick_), shape="line", size=0.018, aspect=0.12, scale=(0.3, 1), seed=173)
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, seed=174)
on   = f.h.smoothstep(0.02, 0.1)
bed  = mix(mix("#4b4138", "#6f6152", d.tone), "#cddbe3", fz.height.smoothstep(0.1, 0.6) * 0.8)
ice  = mix(mix("#8fb0c2", "#c3d6df", r), "#f0f0ee", (f.line_ * 0.8 + 0.35 * (f.h - 0.3)).clamp()) * (0.9 + 0.2 * (d.tone - 0.5))
material(relief=0.08, tile_size=0.08, base=surface(albedo=mix(bed, ice, on), roughness=mix(0.75, 0.16 + 0.15 * r, on), height=mix(0.15 * g + 0.16 * fz.height, 0.22 + f.h, on)))
