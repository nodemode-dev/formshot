# Silver, 20 cm across: quarter arcs turned into each corner
cut = 0.5       # depth of the turned lines
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=6, out="ring id")
def turned(x, y):
    i, j = floor(x), floor(y)
    r = hypot(x - i, y - j)
    return 0.5 + 0.5 * sin(52 * r), 1 + i + 6 * j
q    = turned()
a    = q.ring
b    = tile_random(q.id, seed=43).value
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#c6c5c1", "#ecebe7", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, "#9a938a", mark * 0.5)
material(relief=0.0008, tile_size=0.2, base=surface(albedo=col, metallic=1, roughness=(0.18 + 0.2 * cut * a + 0.08 * b + 0.15 * mark).clamp(), height=0.5 + 0.3 * cut * a + 0.1 * b))
