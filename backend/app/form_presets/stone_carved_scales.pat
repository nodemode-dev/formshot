# Carved stone scales, 60 cm across: roof of a tomb carved with overlapping pointed leaves, each with a raised rib and a rolled rim

worn = 0.4         # how weathered the carving is
@pixel(units=8, out="high id rib")
def leaves(x, y):
    best, who, rb = -9, 0, 0
    for q in range(3):
        row = floor(y) + q - 1
        r = (row + 16) % 8
        s = x + 0.5 * (r % 2)
        n = floor(s)
        c = (n + 16) % 8
        px = s - n - 0.5
        v = (y - row) / 1.75
        if v > 0 and v < 1:
            w = 0.5 if v < 0.45 else 0.5 * sqrt(max(1 - ((v - 0.45) / 0.55) ** 1.7, 0))
            e = w - abs(px)
            if e > 0:
                h = 0.42 * v + 0.12 * smoothstep(e, 0, 0.05) - 0.07 * smoothstep(e, 0.05, 0.12) + 0.1 * smoothstep(abs(px), 0.05, 0.01) + 0.05 * (1 - (px / 0.5) ** 2) - 0.02 * abs(sin(20 * (abs(px) + 0.5 * v)))
                h += 0.33
                if h > best:
                    best, who, rb = h, 1 + c + 8 * r, smoothstep(e, 0.05, 0)
    return best, who, rb
l = leaves()
d = fine_detail(size=0.02, specks=0.5, pits=0.3, seed=1413)
rock_ = palette(colors=[(0, "#8f8e8a"), (0.45, "#a09f9a"), (0.75, "#7d7d7b"), (0.93, "#9a8f7c")], size=0.2, seed=1414) * (0.58 + 0.84 * d.tone)
own = tile_random(l.id, seed=1415).value
w = weather(l.high, id=l.id, amount=0.5, seed=1416)
lost = colonies(size=0.05, amount=0.25 * worn + 0.02, edge=0.8, seed=1417)
stone = mix(rock_ * (0.88 + 0.22 * own), "#4f4b42", 0.6 * w.grime)
material(relief=0.045, tile_size=0.6, base=surface(albedo=stone, roughness=0.8 + 0.14 * d.tone, height=l.high.blur(0.0012) + (0.03 + 0.05 * worn) * d.height - 0.08 * lost.mask * worn))
