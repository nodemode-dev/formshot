# Rose gold, 30 cm across: strips plaited on the slant
proud = 0.6     # spring of the strips
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=6, out="h id")
def plait(x, y):
    u, v = x + y, x - y
    i, j = floor(u), floor(v)
    a, b, n = u - i - 0.5, v - j - 0.5, (i + 12) % 6
    if (i + j) % 2 > 0.5:
        a, b, n = b, a, 20 + (j + 12) % 6
    return smoothstep(0.46 - abs(a), 0, 0.07) * (0.5 + 0.5 * cos(3.1416 * b)), 1 + n
m    = plait()
r    = tile_random(m.id, seed=101).value
a    = fbm(freq=90, octaves=4, gain=0.9, seed=102)
b    = fbm(freq=6, octaves=7, gain=0.66, seed=103)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#d3a08c", "#eec4b2", (0.35 * r + 0.25 * a + 0.4 * m.h).clamp())
col  = mix(col, "#ac8172", mark * 0.5)
material(relief=0.009, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.1 * a + 0.14 * b + 0.15 * mark).clamp(), height=proud * m.h + 0.02 * a))
