# Congelated stone, 80 cm across: garden grotto stone carved into hanging icicles, row over row, rounded and pointed like frozen water

long_ = 0.6        # length of the icicles
@pixel(units=8, out="high id drip")
def ice(x, y, k):
    best, who, dr = 0, 0, 0
    for q in range(4):
        row = floor(y / 2) - q + 1
        r = (row + 16) % 4
        s = x * 2 + 0.5 * (r % 2) + 0.12 * noise(x, y, 0.8, 1.5, 1351)
        for m in range(3):
            n = floor(s) + m - 1
            c = (n + 64) % 16
            px = s - n - 0.5
            l = (1.5 + 2.0 * k) * (0.45 + 0.55 * rnd(c, r, 1352))
            v = (y - 2 * row) / l
            if v > 0 and v < 1:
                w = 0.8 * (1 - v) ** 0.55 * (0.85 + 0.12 * sin(v * 15 + 6 * rnd(c, r, 1353)))
                e = 1 - (px / w) ** 2
                if e > 0:
                    h = sqrt(e) * (0.45 + 0.55 * (1 - v)) * 0.5 + 0.35 + 0.3 * (1 - v) + 0.1 * rnd(c, r, 1354)
                    h = h * smoothstep(v, 0, 0.03)
                    if h > best:
                        best, who, dr = h, 1 + c + 16 * r, v
    return best, who, dr
i = ice(k=long_)
d = fine_detail(size=0.02, specks=0.5, pits=0.15, seed=1356)
rock_ = palette(colors=[(0, "#d9d5cc"), (0.5, "#e6e2d9"), (0.8, "#c9c4b9"), (0.95, "#d3c2a4")], size=0.2, seed=1357) * (0.58 + 0.84 * d.tone)
own = tile_random(i.id, seed=1358).value
stone = mix(rock_ * (0.85 + 0.25 * own), "#7f7867", 0.55 * (0.45 - i.high).smoothstep(0, 0.4))
material(relief=0.09, tile_size=0.8, base=surface(albedo=stone, roughness=0.66 + 0.16 * d.tone, height=i.high + 0.03 * d.height))
