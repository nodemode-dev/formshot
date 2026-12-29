# Rose gold, 30 cm across: groups of five beads, fat in the middle and fine at the sides, on a flat ground
proud = 0.6     # height of the ribs
dirt = 0.3         # grime in the hollows and finger marks
a    = aniso_noise(scale=(256, 6), octaves=3, gain=0.8, seed=41)
b    = fbm(freq=6, octaves=7, gain=0.64, seed=42)
@pixel(units=12, out="v")
def rib(x, y):
    u = x % 4
    v = 0
    for c, w in [(0.5, 0.1), (0.8, 0.16), (1.25, 0.26), (1.7, 0.16), (2.0, 0.1)]:
        v = max(v, sqrt(max(1 - ((u - c) / w) ** 2, 0)) * (0.5 + 2 * w))
    return v
v    = rib()
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#d3a08c", "#eec4b2", (0.4 * v + 0.3 * a + 0.3 * b).clamp())
col  = mix(col, "#ac8172", mark * 0.5)
material(relief=0.005, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.16 + 0.14 * a + 0.1 * b + 0.15 * mark).clamp(), height=proud * v + 0.03 * a))
