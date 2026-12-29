# Stacked birch plywood edges, 30 cm across: thin plies turned light and dark by their grain, glue lines, a few voids
voids = 0.3        # gaps in the core plies
@pixel(units=54, out="height id turn glue uv")
def plies(x, y):
    v = y + 0.12 * fbm(x, y, 9, 3, 3)
    j = floor(v)
    f = v - j
    sheet = (j % 9 == 0) * 1
    return smoothstep(min(f, 1 - f), 0.0, 0.14), 1 + (j + 54) % 54, j % 2, smoothstep(min(f, 1 - f), 0.12, 0.04), (x / 54, f)
p    = plies()
r    = tile_random(p.id, seed=2).value
long  = aniso_noise(scale=(5, 256), octaves=3, gain=0.7, seed=4)
short = scatter(count=9000, size=0.0016, scale=(0.4, 1), evenness=0.3, seed=5)
d    = fine_detail(id=p.id, size=0.03, specks=0.3, pits=0.2, seed=6)
light = mix("#d8b98c", "#ecd5ae", long) * (0.86 + 0.2 * r)
dark  = mix("#b28a5b", "#8c6238", short * 0.6) * (0.9 + 0.2 * r)
hole = scatter(count=26, shape="disc", size=0.02, scale=(0.3, 1), aspect=0.2, evenness=0.2, profile="flat", rough=0.7, seed=7) * p.turn
gone = (hole * (voids + 0.3) - 0.45).smoothstep(0, 0.05)
wood = mix(light, dark, p.turn) * (0.65 + 0.7 * d.tone)
wood = mix(mix(wood, "#5b3a22", p.glue * 0.7), "#2a1b10", gone)
material(relief=0.0014, tile_size=0.3, base=surface(albedo=wood, roughness=0.62 + 0.14 * p.turn, height=0.6 + 0.12 * p.height - 0.1 * p.turn - 0.5 * gone + 0.08 * d.height))
