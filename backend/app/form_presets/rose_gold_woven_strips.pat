# Rose gold, 30 cm across: flat strips plaited over and under
proud = 0.6     # spring of the strips
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=10, out="h id")
def plait(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    if (i + j) % 2 > 0.5:
        a, b = b, a
        i, j = j + 20, i
    e = 0.46 - abs(a)
    return smoothstep(e, 0, 0.06) * (0.55 + 0.45 * cos(3.1416 * b)), 1 + i
m    = plait()
r    = tile_random(m.id, seed=1).value
a    = fbm(freq=90, octaves=4, gain=0.9, seed=2)
b    = fbm(freq=6, octaves=7, gain=0.66, seed=3)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#d3a08c", "#eec4b2", (0.35 * r + 0.25 * a + 0.4 * m.h).clamp())
col  = mix(col, "#ac8172", mark * 0.5)
material(relief=0.009, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.1 * a + 0.14 * b + 0.15 * mark).clamp(), height=proud * m.h + 0.02 * a))
