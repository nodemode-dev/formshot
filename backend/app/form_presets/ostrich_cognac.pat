# Ostrich leather, 25 cm across: raised quill bumps on smooth cognac hide, thickest along the back, a hole in each one
quills = 0.6       # how closely the quills stand
back = waves(shape="sine", freq=(1, 0)).smoothstep(0.05, 0.75)
q    = scatter(density=0.25 + 0.75 * back, count=int(180 + 420 * quills), size=0.0125, scale=(0.55, 1), evenness=0.75, softness=1, profile="dome", rough=0.15, seed=1)
hole = q.height.smoothstep(0.86, 0.97)
crease = fractures(mode="network", scale=30, width=0.0018, wiggle=0.5, branches=0.5, rough=0.2, seed=2).depth
soft = fbm(freq=5, octaves=6, gain=0.6, seed=3)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=4)
hide = mix("#8d4a20", "#c07a41", 0.5 * soft + 0.4 * fine) * (1 - 0.18 * crease)
col  = mix(mix(hide, "#6a3214", q.height.smoothstep(0.1, 0.6) * 0.65), "#2b1208", hole)
material(relief=0.014, tile_size=0.25, base=surface(albedo=col, roughness=0.36 + 0.1 * fine, height=0.3 + 0.6 * q.height.pow(0.7) - 0.45 * hole - 0.06 * crease + 0.05 * soft))
