# Zinc, 30 cm across: rolled with broad flat ribs and one thin bead in each valley
proud = 0.6     # height of the ribs
dirt = 0.3         # grime in the hollows and finger marks
a    = aniso_noise(scale=(256, 6), octaves=3, gain=0.8, seed=41)
b    = fbm(freq=6, octaves=7, gain=0.64, seed=42)
@pixel(units=9, out="v")
def rib(x, y):
    u = x % 3
    bead = sqrt(max(1 - ((u - 2.5) / 0.14) ** 2, 0))
    return max(smoothstep(abs(u - 1), 0.72, 0.6), 0.6 * bead)
v    = rib()
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#9aa1a5", "#bcc2c5", (0.4 * v + 0.3 * a + 0.3 * b).clamp())
col  = mix(col, "#8c9092", mark * 0.5)
material(relief=0.006, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.14 * a + 0.1 * b + 0.15 * mark).clamp(), height=proud * v + 0.03 * a))
