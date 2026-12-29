# Pave diamonds, 1.2 cm across: round brilliant-cut diamonds set close in white gold, thirty-three facets each, held by tiny polished beads

fire = 0.4         # rainbow glints
@pixel(units=4, out="high id tone r")
def pave(x, y):
    f1, bx, by, who = 9, 0, 0, 0
    bead = 9
    for m in range(3):
        for n in range(3):
            j = floor(y) + n - 1
            r = (j + 8) % 4
            i = floor(x - 0.5 * (r % 2)) + m - 1
            px, py = x - i - 0.5 - 0.5 * (r % 2), y - j - 0.5
            d1 = hypot(px, py)
            if d1 < f1:
                f1, bx, by, who = d1, px, py, 1 + (i + 8) % 4 + 4 * r
            bead = min(bead, min(hypot(px - 0.5, py - 0.36), hypot(px + 0.5, py - 0.36)))
            bead = min(bead, min(hypot(px, py - 0.6), hypot(px, py + 0.6)))
    if bead < 0.1:
        return 0.75 + 0.35 * sqrt(1 - (bead / 0.1) ** 2), 0, 0.9, 2
    if f1 > 0.47:
        return 0.55, 0, 0.3, 1
    bx, by = bx / 0.47, by / 0.47
    a0 = 6 * rnd(who, 0, 3651)
    a = atan2(by, bx) / 6.2832 * 8 + a0
    R = f1 / 0.47
    k = floor(a)
    f = a - k - 0.5
    c0, c1 = R * cos(f * 0.7854), R * cos((abs(f) - 0.5) * 0.7854)
    c2 = R * cos((abs(f) - 0.25) * 0.7854)
    zt, zs, zm, zg = 1.0, 1.42 - 0.75 * c1, 1.62 - 1.0 * c0, 1.95 - 1.28 * c2
    z = min(min(zt, zs), min(zm, zg))
    part = 0 if z == zt else (1 if z == zs else (2 if z == zm else 3))
    h2 = floor((a + 0.5) * 2) if part == 3 else k
    if part == 1:
        h2 = floor(a + 0.5) + 20
    g = atan2(by, bx) / 6.2832 * 16 + a0 * 2
    kk = floor(g)
    arrow = 1 if abs(g / 2 - floor(g / 2) - 0.5) * 2 < 0.55 - 0.5 * abs(R - 0.35) else 0
    lit = 0.55 * rnd(floor(h2) + 64 * part, who, 3652) + 0.45 * rnd(kk + 9 * floor(R * 3.2), who, 3653)
    if part == 0:
        lit = 0.3 + 0.7 * rnd(kk + 40 * floor(R * 5), who, 3654) * (1 - 0.7 * arrow)
    return 0.5 + 0.55 * z, who, lit, R
p = pave()
d = fine_detail(size=0.03, specks=0.1, pits=0.01, seed=3661)
gem = (p.id > 0) * 1.0
own = tile_random(p.id, seed=3662).value
ice = ramp(p.tone, [(0.05, "#4f5a66"), (0.25, "#8f9ba8"), (0.5, "#cfd8e0"), (0.75, "#eef0f0")])
bow = ramp(fract(p.tone * 7.3 + own), ["#e09a8a", "#e6d98a", "#9fd9b8", "#9ab8e8", "#d0a0dc"])
ice = mix(ice, bow, fire * (fract(p.tone * 13.7) > 0.72))
gold_ = mix("#c9c8c4", "#efeeea", p.tone)
stone = mix(gold_, ice, gem) * (0.95 + 0.1 * d.tone)
material(relief=0.09, tile_size=0.012, base=surface(albedo=stone, roughness=mix(0.16, 0.05, gem), height=p.high, metallic=1 - gem))
