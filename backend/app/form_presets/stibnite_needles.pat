# Stibnite, 12 cm across: steel-blue blades and needles shooting out in sprays, mirror bright and grooved along their length

sprays = 0.8       # how many sprays
@pixel(units=6, out="high id groove")
def spray(x, y):
    best, who, gr = 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            if rnd(u, v, 3549) < 0.95:
                me = 1 + u + 6 * v
                px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 3546) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 3547) - 0.5)
                an = 6.2832 * rnd(u, v, 3548)
                qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                dirr = 6.2832 * rnd(u, v, 3541)
                lift = 0.35 * rnd(u, v, 3542)
                for q in range(5):
                    a = dirr + 1.3 * (q / 4 - 0.5) + 0.2 * (rnd(q, me, 3543) - 0.5)
                    ex, ey = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
                    L, w = 0.8 + 0.5 * rnd(q, me, 3544), 0.03 + 0.06 * rnd(q, me, 3545) ** 1.5
                    w = w * min(1, (L - ex) / 0.12)
                    if ex > -0.05 and ex < L and abs(ey) < w:
                        s = ey / w
                        z = 0.2 + lift + 0.09 * q + 0.3 * ex + w * 2.2 * (1 - 0.8 * s * s)
                        if z > best:
                            best, who, gr = z, q + 6 * me, 0.5 + 0.5 * cos(s * 14)
    return best, who, gr
s = spray()
own = tile_random(s.id, seed=3551).value
on = (s.id > 0) * (sprays + 0.03 > tile_random(s.id, seed=3552).value)
bed = fbm(freq=14, octaves=8, gain=0.68, seed=3553)
d = fine_detail(size=0.02, specks=0.4, pits=0.15, seed=3554)
steel = mix("#8d95a3", "#dfe4ea", 0.6 * own + 0.4 * s.groove) * (0.9 + 0.2 * d.tone)
rock_ = mix("#8b8378", "#cfc8ba", bed) * (0.64 + 0.72 * d.tone)
stone = mix(rock_, steel, on)
material(relief=0.1, tile_size=0.12, base=surface(albedo=stone, roughness=mix(0.8, 0.18 + 0.1 * s.groove, on), height=mix(0.12 * bed + 0.03 * d.height, s.high, on), metallic=on))
