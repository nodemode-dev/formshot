# Gold, 25 cm across: pressed with long flat lozenges, a bead in each
proud = 0.6     # height of the pattern
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=9, out="dia")
def press(x, y):
    u, v = x + y / 3, x - y / 3
    a, b = u - floor(u) - 0.5, v - floor(v) - 0.5
    return 0.7 * smoothstep(0.43 - max(abs(a), abs(b)), 0, 0.06) + 0.3 * smoothstep(0.12 - hypot(a, b), 0, 0.08)
v    = press()
a    = fbm(freq=60, octaves=4, gain=0.85, seed=81)
b    = fbm(freq=6, octaves=7, gain=0.66, seed=82)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#dcae58", "#f3d694", (0.35 * v + 0.35 * a + 0.3 * b).clamp())
col  = mix(col, "#c09a5a", mark * 0.5)
material(relief=0.005, tile_size=0.25, base=surface(albedo=col, metallic=1, roughness=(0.26 + 0.12 * a + 0.1 * b + 0.15 * mark).clamp(), height=proud * v + 0.04 * a))
