# Carved school desk, 50 cm across: generations of penknife hearts, stars, crosses and initials dug into inky varnished beech
carved= 0.6  # how much is scratched in
ink   = 0.4  # spilt ink
@pixel(units=5, out="cut")
def knife(x, y):
    best = 9
    for m in range(-1, 2):
        for n in range(-1, 2):
            i, j = floor(x) + m, floor(y) + n
            k = i % 5 + 5 * (j % 5)
            if rnd(k, 1, 61) < 0.3 + 0.7 * carved:
                a = (rnd(k, 2, 61) - 0.5) * 1.6
                S = 0.24 + 0.2 * rnd(k, 3, 61)
                dx, dy = x - i - 0.2 - 0.6 * rnd(k, 4, 61), y - j - 0.2 - 0.6 * rnd(k, 5, 61)
                p, q = (dx * cos(a) + dy * sin(a)) / S, (dy * cos(a) - dx * sin(a)) / S
                p += 0.05 * noise(x, y, 0.15, 0.15, 62)
                q += 0.05 * noise(x, y, 0.15, 0.15, 63)
                w = floor(rnd(k, 6, 61) * 7)
                d = 9
                if w < 1:
                    u = abs(p)
                    r = hypot(u - 0.42, q + 0.2) - 0.45
                    d = abs(max(min(r, max((u + q * 0.85 - 0.7) * 0.76, -q - 0.2)), -9))
                elif w < 2:
                    for g in range(5):
                        t0, t1 = g * 2.51327 - 1.5708, (g + 1) * 2.51327 - 1.5708
                        c, z = line(p, q, 0.95 * cos(t0), 0.95 * sin(t0), 0.95 * cos(t1), 0.95 * sin(t1))
                        d = min(d, c)
                elif w < 3:
                    d = min(min(abs(p - 0.3), abs(p + 0.3)) + 9 * (abs(q) > 0.95), min(abs(q - 0.3), abs(q + 0.3)) + 9 * (abs(p) > 0.95))
                    d = min(d, abs(hypot(p, q) - 0.18))
                elif w < 4:
                    c, z = line(p, q, -0.8, 0.8, -0.4, -0.8)
                    d, z = line(p, q, 0, 0.8, -0.4, -0.8)
                    d = min(d, c)
                    c, z = line(p, q, -0.6, 0.15, -0.2, 0.15)
                    d = min(d, c)
                    d = min(d, max(abs(p - 0.4), abs(q + 0.0) - 0.8))
                    d = min(d, abs(hypot(p - 0.4, q + 0.4) - 0.38) + 9 * (p < 0.4))
                elif w < 5:
                    d = abs(hypot(p, q) - 0.8)
                    d = min(d, min(hypot(abs(p) - 0.3, q + 0.25), abs(hypot(p, q) - 0.45) + 9 * (q < 0.12)))
                elif w < 6:
                    c, z = line(p, q, -0.8, 0.8, -0.8, -0.8)
                    d, z = line(p, q, -0.8, -0.8, 0, 0.3)
                    d = min(d, c)
                    c, z = line(p, q, 0, 0.3, 0.8, -0.8)
                    d = min(d, c)
                    c, z = line(p, q, 0.8, -0.8, 0.8, 0.8)
                    d = min(d, c)
                else:
                    f = (p + 1) * 2.5
                    d = abs(f - round(f)) / 2.5 + 9 * (abs(q) > 0.7 or abs(p) > 0.9)
                    c, z = line(p, q, -0.95, 0.5, 0.75, -0.5)
                    d = min(d, c)
                best = min(best, d * S / (0.6 + 0.7 * rnd(k, 7, 61)))
    return smoothstep(best, 0.022, 0.006)
c    = knife()
w    = wood_grain(ring_scale=7, ring_warp=0.4, fiber_scale=240, fiber_strength=0.5, knots=0.05, checks=0.12, direction="x", seed=4465)
line_ = scratches(count=500, length=(0.03, 0.2), width=0.0012, angle_spread=360, curve=0.2, breakup=0.3, seed=1343)
spill = colonies(size=0.09, amount=0.05 + 0.3 * ink, rough=0.1, form="patch", seed=3917).mask
soft = fbm(freq=4, octaves=7, gain=0.62, seed=5396)
d    = fine_detail(size=0.02, specks=0.35, pits=0.15, seed=5786)
wood = ramp(w.grain, [(0, "#7a4a28"), (0.5, "#a87243"), (1, "#c8975f")]) * (0.7 + 0.35 * soft + 0.3 * d.tone)
wood = mix(wood, "#262f4a", spill * 0.8)
wood = mix(mix(wood, "#3a2115", line_ * 0.5), mix("#24170f", "#4f3420", d.tone), c.cut * 0.9)
material(relief=0.005, tile_size=0.5, base=surface(albedo=wood, roughness=0.34 + 0.25 * soft.smoothstep(0.45, 0.7) + 0.35 * c.cut + 0.15 * line_, height=0.8 + 0.05 * w.height - 0.6 * c.cut - 0.1 * line_))
