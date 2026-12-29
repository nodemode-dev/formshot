# Holed cheese, 20 cm across: smooth waxy yellow, round eyes with shiny walls, fine knife ripple and sweat beads
eyes = 0.5         # number of holes
a    = scatter(count=int(14 + 30 * eyes), size=0.075, scale=(0.3, 1), evenness=0.75, softness=1, rough=0.08, value=(0.8, 1), seed=1)
b    = scatter(count=int(30 + 80 * eyes), size=0.014, scale=(0.3, 1), evenness=0.5, softness=1, value=(0.7, 1), seed=2)
hole = max(a.height.pow(0.5), 0.35 * b.height.pow(0.5))
cut  = warp(waves(shape="sine", freq=(3, 42)), amount=0.03, freq=3, octaves=3, seed=3)
soft = fbm(freq=6, octaves=6, gain=0.6, seed=4)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=5)
bead = scatter(count=300, size=0.004, scale=(0.3, 1), softness=1, seed=6)
col  = mix("#e0ac4a", "#f6d684", 0.45 * soft + 0.35 * fine + 0.2 * cut)
material(relief=0.055, tile_size=0.2, base=surface(albedo=mix(col, "#b97d26", hole * 0.55), roughness=0.38 + 0.12 * fine - 0.14 * hole - 0.2 * bead, height=0.85 - 0.8 * hole + 0.02 * cut * (1 - hole) + 0.02 * soft + 0.03 * bead))
