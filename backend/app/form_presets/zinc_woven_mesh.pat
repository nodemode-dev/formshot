# Zinc, 6 cm across: wire in twill, over two and under two
dull = 0.3      # dullness of the wire
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=16, out="h id gap")
def mesh(x, y):
    u, v = x * 1, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    s = 1 - 2 * ((i + j) % 4 < 2)
    p = sqrt(max(1 - (a / 0.36) ** 2, 0)) * (0.62 + 0.3 * s * cos(3.1416 * b)) * (abs(a) < 0.36)
    q = sqrt(max(1 - (b / 0.36) ** 2, 0)) * (0.62 - 0.3 * s * cos(3.1416 * a)) * (abs(b) < 0.36)
    if p > q:
        return p, 1 + i, 0
    return q, 1001 + j, abs(a) > 0.36 and abs(b) > 0.36
m    = mesh()
a    = aniso_noise(scale=(120, 120), octaves=3, gain=0.8, seed=61)
b    = tile_random(m.id, seed=62).value
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#9aa1a5", "#bcc2c5", (0.6 * m.h + 0.2 * a + 0.2 * b).clamp())
col  = mix(col, "#8c9092", mark * 0.5)
open_ = 1 - m.gap
material(relief=0.005, tile_size=0.06, base=surface(albedo=col, metallic=1, roughness=(0.2 + 0.4 * dull * a + 0.08 * b + 0.15 * mark).clamp(), height=m.h, opacity=open_))
