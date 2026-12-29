# Coffers with rosettes, 1.2 m across: vault stone sunk into stepped squares, a many-petalled rose in the middle of each

petals = 8         # petals of the outer ring (6 to 12)
@pixel(units=3, out="high id deep")
def coffer(x, y, n):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = max(abs(px), abs(py))
    h = 1.0
    h -= 0.22 * smoothstep(e, 0.43, 0.42) + 0.22 * smoothstep(e, 0.365, 0.355) + 0.2 * smoothstep(e, 0.31, 0.3)
    egg = abs(sin((px if abs(px) < abs(py) else py) * 3.1416 * 14))
    if e > 0.365 and e < 0.42:
        h += 0.12 * egg * (1 - ((e - 0.3925) / 0.0275) ** 2)
    r, th = hypot(px, py), atan2(py, px)
    for q in range(3):
        m = n if q < 2 else 5
        R = 0.265 - 0.085 * q
        a = th * m / 6.2832 + 0.5 * (q % 2)
        f = (a - floor(a) - 0.5) * 2
        lim = R * (1 - 0.32 * abs(f) ** 2.5)
        if r < lim:
            z = r / R
            pet = 0.36 + 0.13 * q + 0.24 * sin(min(z * 1.15, 1) * 3.0) * (1 - 0.55 * f * f) - 0.1 * smoothstep(abs(f), 0.1, 0) * z
            h = max(h if q == 0 else 0, pet) if q == 0 else pet
    if r < 0.05:
        h = 0.62 + 0.25 * sqrt(1 - (r / 0.05) ** 2)
    return h, 1 + i + 3 * j, 1 - smoothstep(e, 0.3, 0.42)
c = coffer(petals)
d = fine_detail(size=0.02, specks=0.5, pits=0.12, seed=1423)
rock_ = palette(colors=[(0, "#c4ad84"), (0.45, "#d2bf99"), (0.75, "#b39a70"), (0.93, "#a98a62")], size=0.2, seed=1424) * (0.58 + 0.84 * d.tone)
w = weather(c.high, id=c.id, amount=0.45, seed=1425)
stone = mix(rock_, "#77613f", 0.55 * w.grime)
stone = mix(stone, "#e3d5b7", 0.4 * w.worn)
material(relief=0.07, tile_size=1.2, base=surface(albedo=stone, roughness=0.74 + 0.14 * d.tone, height=0.85 * c.high + 0.02 * d.height))
