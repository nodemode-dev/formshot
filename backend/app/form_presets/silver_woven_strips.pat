# Silver, 30 cm across: broad strips crossed by narrow ones
proud = 0.6     # spring of the strips
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=8, out="h id")
def plait(x, y):
    i, j = floor(x), floor(y * 3)
    a, b = x - i - 0.5, y * 3 - j - 0.5
    if (i + j) % 2 > 0.5:
        return smoothstep(0.45 - abs(b), 0, 0.1) * (0.5 + 0.5 * cos(3.1416 * a)), 30 + j
    return smoothstep(0.48 - abs(a), 0, 0.05) * (0.55 + 0.35 * cos(3.1416 * b)), 1 + i
m    = plait()
r    = tile_random(m.id, seed=101).value
a    = fbm(freq=90, octaves=4, gain=0.9, seed=102)
b    = fbm(freq=6, octaves=7, gain=0.66, seed=103)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#c6c5c1", "#ecebe7", (0.35 * r + 0.25 * a + 0.4 * m.h).clamp())
col  = mix(col, "#9a938a", mark * 0.5)
material(relief=0.008, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.1 * a + 0.14 * b + 0.15 * mark).clamp(), height=proud * m.h + 0.02 * a))
