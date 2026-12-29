# Castle wall, 2.4 m across: big rough-dressed blocks gone green in the joints, chips, lead-grey crust and water runs
green = 0.4        # algae and moss
m    = masonry(count=(4, 8), style="coursed", wear=0.8, mortar=0.4, uneven=0.6, gap=0.007, course_var=0.4, length_var=0.4, height_var=0.6, seed=1)
d    = fine_detail(id=m.id, size=0.04, specks=0.45, pits=0.4, seed=3)
w    = weather(height=m.height, id=m.id, amount=0.45, wear=0.4, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
stone = palette(id=m.id, colors=[(0, "#6d6a64"), (0.4, "#85817a"), (0.7, "#5c5a57"), (1, "#9a9285")], size=0.15, seed=6) * (0.4 + 0.45 * m.tone + 0.6 * d.tone)
grow = (soft + 0.4 * m.gap - 0.75 + 0.35 * green).smoothstep(0, 0.12)
col  = mix(mix(stone, "#a29a8a", m.gap * 0.5), "#33312e", max(w.grime * 0.6, w.runs * 0.5))
col  = mix(mix(col, "#bdb5a6", w.worn * 0.35), mix("#48551f", "#80904a", d.tone), grow * 0.8)
material(relief=0.03, tile_size=2.4, base=surface(albedo=col, roughness=0.92, height=m.height + 0.05 * d.height + 0.03 * grow))
