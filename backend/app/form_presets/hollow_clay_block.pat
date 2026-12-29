# Ribbed clay blocks, 1.4 m across: extruded orange blocks with scored faces, sloppy grey joints squeezed out, fire marks
slop = 0.5         # mortar squeezed out of the joints
t    = tiles(count=(4, 6), row_offset=0.5, gap=0.01, bevel=0.003, height_var=0.15, wear=0.5, seed=1)
r    = tile_random(t.id, seed=2).value
rib  = (t.uv.y * 9).fract()
groove = ((rib - 0.5) * (rib - 0.5) * 4).smoothstep(0.55, 0.95)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.3, cracks=0.2, seed=3)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=4)
drag = aniso_noise(scale=(6, 200), octaves=4, gain=0.7, seed=5)
face = t.height.smoothstep(0.1, 0.5)
out_ = (t.edge * 0.6 + 0.8 * soft - 1.02 + 0.3 * slop).smoothstep(0, 0.05)
clay = mix("#b3603a", "#d48a5e", 0.5 * r + 0.3 * drag + 0.2 * d.tone) * (0.7 + 0.5 * d.tone) * (1 - 0.35 * groove)
clay = mix(clay, "#6b4034", soft.smoothstep(0.58, 0.8) * 0.5)
mort = mix("#8e8a82", "#b5b0a6", fbm(freq=90, octaves=5, gain=0.9, seed=6))
grey = max(1 - face, out_)
material(relief=0.016, tile_size=1.4, base=surface(albedo=mix(clay, mort, grey), roughness=0.92, height=mix(0.62 - 0.22 * groove + 0.05 * drag, 0.4 + 0.45 * out_ + 0.08 * d.height, grey)))
