# Steel, 30 cm across: polished, with satin rings etched into it
swirls = 0.4    # fine scratches from polishing
dirt = 0.3         # grime in the hollows and finger marks
a    = scratches(count=1800, length=(0.01, 0.06), width=0.0005, angle_spread=180, curve=0.6, seed=1)
b    = fbm(freq=5, octaves=6, gain=0.6, seed=2)
@pixel(units=1)
def etch(x, y):
    i, j = floor(x * 5), floor(y * 5)
    a, b = x * 5 - i - 0.5, y * 5 - j - 0.5
    d = sqrt(a * a + b * b)
    return max(smoothstep(abs(d - 0.36), 0.075, 0.065), smoothstep(d, 0.13, 0.12))
mat  = etch()
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#a6a9ac", "#ccd0d2", (0.7 + 0.3 * b).clamp())
col  = col * (1 - 0.18 * mat)
col  = mix(col, "#8d8a86", mark * 0.5)
material(relief=0.0004, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.05 + 0.34 * mat + 0.2 * swirls * a + 0.05 * b + 0.15 * mark).clamp(), height=0.6 - 0.3 * swirls * a + 0.05 * b - 0.15 * mat))
