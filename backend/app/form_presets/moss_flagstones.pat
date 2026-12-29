# Overgrown garden path, 1.8 m across: grey slabs sunk at odd levels, thick moss cushions and grass blades in every joint
moss = 0.55        # how far the moss has crept over
t    = ashlar(count=(3, 4), course_var=0.5, length_var=0.5, gap=0.022, bevel=0.012, height_var=0.5, size_var=0.25, corner=0.014, wear=0.7, seed=1)
d    = fine_detail(id=t.id, size=0.05, specks=0.5, pits=0.4, cracks=0.3, seed=3)
fuzz = fbm(freq=90, octaves=5, gain=0.95, seed=4)
big  = fbm(freq=9, octaves=6, gain=0.62, seed=5)
grow = (t.edge * 0.9 + 0.7 * big - 0.95 + 0.45 * moss).smoothstep(0, 0.14)
gr   = plants(density=grow, habit="grass", count=70, size=0.05, leaf=0.003, fullness=0.6, upright=0.3, dead=0.2, seed=6)
stone = palette(id=t.id, colors=[(0, "#77756f"), (0.5, "#8d8a83"), (0.8, "#67655f"), (1, "#a09a8e")], size=0.15, seed=7) * (0.5 + d.tone)
green = ramp(0.6 * fuzz + 0.4 * big, [(0.2, "#2a3614"), (0.5, "#536b25"), (0.8, "#8fa445")])
material(relief=0.035, tile_size=1.8, base=surface(albedo=mix(stone, green, grow), roughness=mix(0.8, 0.95, grow), height=mix(0.55 * t.height + 0.1 * d.height, 0.42 + 0.22 * big + 0.12 * fuzz, grow)), layers=[
    layer("blades", surface(albedo=mix(mix("#3f5a22", "#86a34a", gr.tip), "#b5a565", gr.dry), roughness=0.6, height=0.72 + 0.12 * gr.height), mask=gr.leaf, height=replace(level=0, scale=1), small=True)])
