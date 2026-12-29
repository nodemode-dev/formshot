# Bookmatched marble, 3 m across: four slabs opened like a book: the same dark veins mirrored left and right, up and down, in gold and grey on white

veins = 0.6        # strength of the veins
@pixel(units=2, out="a b c seam")
def mirror_(x, y):
    x, y = (x + 0.37) % 2, (y + 0.29) % 2
    u, v = abs(x - 1), abs(y - 1)
    s, t = u + 0.33 * fbm(u + 5, v + 3, 0.9, 0.9, 1631, 6), v + 0.33 * fbm(u + 9, v + 7, 0.9, 0.9, 1632, 6)
    g = s * 0.9 + t * 1.25
    l1 = abs(fbm(s + 2, t, 0.8, 0.5, 1633, 6))
    m = g * 1.35 + 0.1
    l2 = abs(m - floor(m) - 0.5) * 2
    c = fbm(s, t + 1, 0.4, 0.4, 1634, 7, 0.6)
    e = min(min(u, 1 - u), min(v, 1 - v))
    return l1, l2, c, e
m = mirror_()
d = fine_detail(size=0.01, specks=0.3, pits=0.03, seed=1636)
bold = (0.2 - m.b + 0.1 * m.c).smoothstep(0, 0.16)
line = (0.05 - m.a).smoothstep(0, 0.05)
haze = (0.5 - m.b + 0.3 * m.c).smoothstep(0, 0.5)
white = mix("#dfdbd3", "#f0ede6", d.tint)
stone = mix(white, "#c9b28a", 0.55 * haze * veins)
stone = mix(stone, "#8a8b8c", (veins * 0.9 * line))
stone = mix(stone, mix("#4a4a4d", "#8c6b3c", (0.5 + 1.6 * m.c).clamp()), (veins * 1.4 * bold).clamp())
seam = (0.003 - m.seam).smoothstep(0, 0.002)
stone = mix(stone, "#8d8a84", 0.6 * seam) * (0.75 + 0.5 * d.tone)
material(relief=0.0004, tile_size=3, base=surface(albedo=stone, roughness=0.09 + 0.08 * d.tone, height=0.5 + 0.08 * d.height - 0.2 * seam))
