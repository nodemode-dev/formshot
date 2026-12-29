# Steel, 30 cm across: flat strips in twill, over two and under two
proud = 0.6     # spring of the strips
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=12, out="h id")
def plait(x, y):
    i, j = floor(x), floor(y)
    a, b, n, t = x - i - 0.5, y - j - 0.5, i, (y + i) / 4
    if (i + j) % 4 > 1:
        a, b, n, t = b, a, j + 20, (x + j + 2) / 4
    f = t - floor(t)
    return smoothstep(0.46 - abs(a), 0, 0.06) * (0.6 + 0.4 * sin(3.1416 * min(f * 2, 1))), 1 + n
m    = plait()
r    = tile_random(m.id, seed=101).value
a    = fbm(freq=90, octaves=4, gain=0.9, seed=102)
b    = fbm(freq=6, octaves=7, gain=0.66, seed=103)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#a6a9ac", "#ccd0d2", (0.35 * r + 0.25 * a + 0.4 * m.h).clamp())
col  = mix(col, "#8d8a86", mark * 0.5)
material(relief=0.008, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.1 * a + 0.14 * b + 0.15 * mark).clamp(), height=proud * m.h + 0.02 * a))
