# Desert playa, 2 m across: flat pale polygons with a second net of hairline cracks, curled chips and blown sand in the gaps
sand_in = 0.45     # how far sand has filled the cracks
a    = fractures(mode="network", scale=6, width=0.014, width_var=0.5, wiggle=0.35, branches=0.35, rough=0.4, seed=1)
b    = fractures(mode="network", scale=17, width=0.0035, wiggle=0.4, branches=0.4, rough=0.4, seed=2)
r    = tile_random(a.id, seed=3).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.35, seed=4)
soft = fbm(freq=6, octaves=8, gain=0.66, seed=5)
gap  = a.depth.smoothstep(0.1, 0.5)
fill = (0.4 * soft + sand_in - 0.35).smoothstep(0, 0.3)
clay = palette(colors=[(0, "#c0a585"), (0.5, "#d0b898"), (0.8, "#b19374"), (1, "#dccab0")], size=0.12, seed=6) * (0.48 + 0.12 * r + 0.92 * d.tone)
dark = mix("#5f4a36", "#c9ab80", fill)
edge = (0.02 - a.dist).smoothstep(0, 0.02)
col  = mix(mix(clay, "#7d6348", b.depth.smoothstep(0.2, 0.6) * 0.6), dark, gap)
material(relief=0.018, tile_size=2.0, base=surface(albedo=col, roughness=0.94, height=0.6 + 0.08 * r + 0.1 * edge * (1 - gap) - 0.55 * a.depth * (1 - 0.7 * fill) - 0.12 * b.depth + 0.08 * d.height + 0.05 * soft))
