# Hippopotamus hide, 60 cm across: smooth thick skin, slate violet turning pink, a net of fine cracks and a few whisker pits, wet
wet = 0.7          # wet shine
pink = 0.5         # pink in the thin places
n1   = fractures(mode="network", scale=9, width=0.0032, width_var=0.7, wiggle=0.6, branches=0.8, rough=0.3, seed=691).depth
n2   = worley(scale=34, stretch=2, along="x", bend=0.4, seed=692).border
net  = (0.09 - n2).smoothstep(0, 0.09)
roll = fbm(freq=3, octaves=3, gain=0.45, seed=693).smoothstep(0.25, 0.75)
pit  = scatter(count=120, evenness=0.7, size=0.0035, scale=(0.5, 1), softness=1, seed=694).height
soft = fbm(freq=3, octaves=6, gain=0.58, seed=695)
fine = fbm(freq=90, octaves=5, gain=0.8, seed=696)
grey = mix("#57505a", "#857a80", 0.6 * soft + 0.4 * fine)
col  = mix(grey, "#c4918a", (soft * 0.6 + 0.5 * (1 - roll)).smoothstep(0.5, 0.8) * pink)
col  = mix(col, "#4a3f45", max(max(n1, 0.35 * net), pit) * 0.6)
material(relief=0.03, tile_size=0.6, base=surface(albedo=col, roughness=(0.62 - 0.45 * wet + 0.2 * net + 0.12 * fine).clamp(0.08, 1), height=0.42 * roll + 0.2 * soft - 0.2 * n1 - 0.1 * net - 0.05 * pit))
