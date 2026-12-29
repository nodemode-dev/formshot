# Rose gold, 20 cm across: sunbursts brushed outward from centres
cut = 0.5       # depth of the turned lines
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=3, out="ring id")
def turned(x, y):
    i, j = floor(x), floor(y)
    t = atan2(y - j - 0.5, x - i - 0.5)
    n = floor((t + 3.1416) * 57.2958)
    return 0.3 * rnd(n % 360, i + 3 * j, 5) + 0.35 + 0.35 * cos(2 * t + 1.6 * (i + j)), 1 + i + 3 * j
q    = turned()
a    = q.ring
b    = tile_random(q.id, seed=43).value
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#d3a08c", "#eec4b2", (0.8 * a + 0.2 * b).clamp())
col  = mix(col, "#ac8172", mark * 0.5)
material(relief=0.0006, tile_size=0.2, base=surface(albedo=col, metallic=1, roughness=(0.18 + 0.2 * cut * a + 0.08 * b + 0.15 * mark).clamp(), height=0.5 + 0.3 * cut * a + 0.1 * b))
