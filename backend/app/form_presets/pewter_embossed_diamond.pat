# Pewter, 25 cm across: pressed with small raised diamonds
proud = 0.6     # height of the diamonds
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=14, out="dia")
def press(x, y):
    u, v = x + y, x - y
    a, b = abs(u - floor(u) - 0.5), abs(v - floor(v) - 0.5)
    return smoothstep(0.42 - max(a, b), 0, 0.3)
v    = press()
a    = fbm(freq=60, octaves=4, gain=0.85, seed=1)
b    = fbm(freq=6, octaves=7, gain=0.66, seed=2)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#95958f", "#b5b4ae", (0.35 * v + 0.35 * a + 0.3 * b).clamp())
col  = mix(col, "#86847c", mark * 0.5)
material(relief=0.006, tile_size=0.25, base=surface(albedo=col, metallic=1, roughness=(0.26 + 0.12 * a + 0.1 * b + 0.15 * mark).clamp(), height=proud * v + 0.04 * a))
