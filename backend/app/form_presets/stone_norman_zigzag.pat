# Norman zigzag carving, 90 cm across: round-arched church carving: rolls and hollows running in bold zigzags, cut deep in pale limestone

worn = 0.4         # wear of the carving
@pixel(units=6, out="high fold")
def zig(x, y):
    f = abs(x - floor(x) - 0.5) * 2
    t = y + 0.62 * f
    n = floor(t / 1.5)
    v = (t / 1.5 - n) * 1.5
    s = 0.63
    h = 0.12
    if v < 0.6:
        h = 0.3 + 0.62 * sqrt(max(1 - ((v - 0.3) / 0.3) ** 2, 0))
    elif v < 0.72:
        h = 0.3
    elif v < 1.02:
        h = 0.25 + 0.36 * sqrt(max(1 - ((v - 0.87) / 0.15) ** 2, 0))
    else:
        h = 0.3 - 0.25 * sqrt(max(1 - ((v - 1.26) / 0.24) ** 2, 0))
    return h, min(f, 1 - f)
z = zig()
d = fine_detail(size=0.025, specks=0.5, pits=0.3, seed=1512)
rock_ = palette(colors=[(0, "#bfb193"), (0.45, "#cec2a7"), (0.75, "#a99b7d"), (0.92, "#9c9684")], size=0.22, seed=1513) * (0.58 + 0.84 * d.tone)
w = weather(z.high, amount=0.55, seed=1514)
lost = colonies(size=0.07, amount=0.06 + 0.3 * worn, edge=0.8, seed=1515)
stone = mix(rock_, "#5f5845", 0.65 * w.grime)
stone = mix(stone, "#ddd3bb", 0.5 * lost.mask * worn)
material(relief=0.075, tile_size=0.9, base=surface(albedo=stone, roughness=0.84 + 0.12 * d.tone, height=z.high.blur(0.001 + 0.005 * worn) + (0.03 + 0.05 * worn) * d.height - 0.12 * worn * lost.height * lost.mask))
