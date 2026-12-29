# Blue pearl granite, 60 cm across: coarse feldspar blades that flash silver-blue at their own angle, dark between
flash = 0.6        # share of blades that catch the light
w    = worley(scale=22, bend=0.4, stretch=2, seed=1)
r, s = tile_random(w.id, seed=2).value, tile_random(w.id, seed=3).value
twin = 0.5 + 0.5 * sin(6.2832 * 40 * (gradient(freq=(1, 1)) * r + gradient(freq=(1, 2), phase=0.3) * (1 - r)))
d    = fine_detail(size=0.01, specks=0.45, pits=0.05, seed=4)
face = w.border.smoothstep(0.02, 0.05)
blade = ramp(s, [(0, "#1c2126"), (0.4, "#2f3a45"), (0.65, "#566b80"), (0.85, "#93aabf")]) * (0.6 + 0.5 * d.tone + 0.35 * twin * s)
lit  = (s - 1 + flash).smoothstep(0, 0.05) * face
bed  = mix("#111214", "#2f2f30", d.tint)
material(relief=0.0005, tile_size=0.6, base=surface(albedo=mix(bed, blade, face), roughness=0.22 - 0.13 * lit + 0.06 * d.tone, height=0.5 + 0.12 * d.height + 0.06 * (r - 0.5)))
