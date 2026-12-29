# Aluminium, 40 cm across: pressed into overlapping scales
proud = 0.6     # lift of the scales
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=10, out="h id")
def scales(x, y):
    for k in range(2):
        j = floor(y * 2) + k
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        dx, dy = x - (i + off + 0.5), y - j * 0.5
        r = hypot(dx, dy)
        if r < 0.5:
            return 0.3 + 0.7 * (0.5 - dy) * smoothstep(0.5 - r, 0, 0.06), 1 + (i + 10) % 10 + 10 * ((j + 20) % 20)
    return 0, 0
m    = scales()
r    = tile_random(m.id, seed=1).value
a    = aniso_noise(scale=(300, 8), octaves=3, gain=0.8, seed=2)
b    = fbm(freq=7, octaves=7, gain=0.66, seed=3)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#b9bbbd", "#dcdddf", (0.35 * r + 0.3 * a + 0.35 * b).clamp())
col  = mix(col, "#a0a19f", mark * 0.5)
material(relief=0.01, tile_size=0.4, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.1 * a + 0.12 * b + 0.08 * r + 0.15 * mark).clamp(), height=proud * m.h + 0.05 * r + 0.02 * a))
