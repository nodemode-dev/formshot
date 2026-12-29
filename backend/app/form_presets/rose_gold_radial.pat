# Rose gold, 20 cm across: small overlapping turned circles in rows
cut = 0.5       # depth of the turned lines
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=8, out="ring id")
def turned(x, y):
    best, me = 0, 0
    for k in range(3):
        for m in range(3):
            i, j = floor(x) + k - 1, floor(y) + m - 1
            r = hypot(x - i - 0.5, y - j - 0.5)
            if r < 0.72:
                best, me = 0.5 + 0.5 * sin(38 * r), 1 + (i + 8) % 8 + 8 * ((j + 8) % 8)
    return best, me
q    = turned()
a    = q.ring
b    = tile_random(q.id, seed=1).value
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#d3a08c", "#eec4b2", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, "#ac8172", mark * 0.5)
material(relief=0.0008, tile_size=0.2, base=surface(albedo=col, metallic=1, roughness=(0.18 + 0.2 * cut * a + 0.08 * b + 0.15 * mark).clamp(), height=0.5 + 0.3 * cut * a + 0.1 * b))
