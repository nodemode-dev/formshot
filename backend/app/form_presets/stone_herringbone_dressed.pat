# Herringbone dressed stone, 60 cm across: old pick work: rows of slanted strokes that turn left and right by turns, cut by hand into buff stone

bite = 0.6         # depth of the strokes
@pixel(units=24, out="cut row")
def pick_(x, y):
    row = floor(y / 3 + 0.06 * noise(x, y, 4, 4, 1471))
    f = y / 3 + 0.06 * noise(x, y, 4, 4, 1471) - row
    r = (row + 16) % 8
    way = 1 if r % 2 == 0 else -1
    t = x + way * f * 1.9 + 0.2 * noise(x, y, 2, 2, 1472)
    n = floor(t)
    m = (n + 48) % 24
    g = t - n - 0.5 - 0.2 * (rnd(m, r, 1473) - 0.5)
    v = max(1 - abs(g) * (3.2 + 1.5 * rnd(m, r, 1474)), 0)
    v *= smoothstep(min(f, 1 - f), 0.02 + 0.06 * rnd(m, r, 1475), 0.16 )
    return v ** 0.8, r + 1
p = pick_()
d = fine_detail(size=0.02, specks=0.5, pits=0.25, seed=1477)
rock_ = palette(colors=[(0, "#c08f4f"), (0.45, "#d0a464"), (0.75, "#a97a42"), (0.93, "#dcbb83")], size=0.2, seed=1478) * (0.58 + 0.84 * d.tone)
sand = fbm(freq=120, octaves=4, gain=0.9, seed=1479)
stone = mix(rock_, "#8a6233", 0.5 * p.cut) * (0.8 + 0.4 * sand)
material(relief=0.022, tile_size=0.6, base=surface(albedo=stone, roughness=0.88 + 0.08 * d.tone, height=0.75 - 0.55 * bite * p.cut + 0.08 * d.height + 0.05 * sand))
