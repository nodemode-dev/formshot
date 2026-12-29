# Seersucker, 20 cm across: flat white stripes between blue ones that crinkle into small puffs
puff = 0.6         # how high the stripes crinkle
w    = weave(count=260, rows=250, width=1.0, rough=0.4, fibres=8, hairs=0.08, seed=1)
band = waves(shape="sine", freq=(14, 0)).smoothstep(0.35, 0.65)
crimp = aniso_noise(scale=(22, 44), octaves=3, gain=0.5, seed=2)
fine = aniso_noise(scale=(40, 90), octaves=2, gain=0.5, seed=3)
bump = band * (0.75 * crimp + 0.25 * fine)
r    = tile_random(w.id, seed=4).value
line = band * waves(shape="square", freq=(56, 0)).blur(0.0015)
cloth = mix(mix("#d2d3d0", "#f3f2ec", w.tone), mix("#4d6c9c", "#8aa6cc", w.tone), line) * (0.86 + 0.14 * r)
material(relief=0.018, tile_size=0.2, base=surface(albedo=cloth, roughness=0.83, height=puff * bump + 0.06 * w.height))
