# Zinc, 30 cm across: polished and satin zigzags in turn
swirls = 0.4    # fine scratches from polishing
dirt = 0.3         # grime in the hollows and finger marks
a    = scratches(count=1800, length=(0.01, 0.06), width=0.0005, angle_spread=180, curve=0.6, seed=1)
b    = fbm(freq=5, octaves=6, gain=0.6, seed=2)
@pixel(units=1)
def etch(x, y):
    u = x * 4 - floor(x * 4)
    return floor(y * 14 + 3 * abs(u - 0.5)) % 2
mat  = etch()
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#9aa1a5", "#bcc2c5", (0.7 + 0.3 * b).clamp())
col  = col * (1 - 0.18 * mat)
col  = mix(col, "#8c9092", mark * 0.5)
material(relief=0.0004, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.05 + 0.34 * mat + 0.2 * swirls * a + 0.05 * b + 0.15 * mark).clamp(), height=0.6 - 0.3 * swirls * a + 0.05 * b - 0.15 * mat))
