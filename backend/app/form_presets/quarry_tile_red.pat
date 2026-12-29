# Red quarry tiles from a kitchen floor, 1.2 m across: dense clay, black cores showing at chips, greasy in the joints
grease = 0.5       # dark film gathered along the joints
t    = tiles(count=(8, 8), row_offset=0.5, gap=0.005, bevel=0.004, height_var=0.08, wear=0.7, seed=1)
d    = fine_detail(id=t.id, size=0.03, specks=0.6, pits=0.35, seed=2)
clay = palette(id=t.id, colors=[(0, "#7a3526"), (0.5, "#8c4430"), (0.8, "#6a2d22"), (1, "#a05a40")], size=0.1, speckle=0.5, seed=3) * (0.5 + d.tone)
w    = weather(height=t.height, id=t.id, amount=0.4, wear=0.5, seed=4)
face = t.height.smoothstep(0.05, 0.35)
dark = mix(clay, "#2a211d", (t.edge.smoothstep(0, 0.9) * 0.6 + 0.5 * w.grime) * grease)
joint = mix("#3b3531", "#5d564f", d.tint)
material(relief=0.003, tile_size=1.2, base=surface(albedo=mix(joint, mix(dark, "#b2705a", w.worn * 0.35), face),
    roughness=mix(0.9, 0.5 + 0.2 * d.tone - 0.14 * w.grime, face), height=0.8 * t.height + 0.14 * d.height))
