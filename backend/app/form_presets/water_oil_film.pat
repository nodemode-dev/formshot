# Oil film on water, 1 m across: thin petrol sheen curling in rainbow rings over a black puddle, folded and stretched by the flow
f = vec2(fbm(freq=2, octaves=3, gain=0.45, seed=81) - 0.5, fbm(freq=2, octaves=3, gain=0.45, seed=82) - 0.5)
sheen = 0.6        # strength of the colours
g    = warp(fbm(freq=3, octaves=4, gain=0.5, seed=83), by=f, amount=0.3)
g2   = warp(g, amount=0.05, freq=7, octaves=3, seed=84)
fine = warp(aniso_noise(scale=(5, 60), octaves=3, gain=0.5, seed=85), by=f, amount=0.4)
thick_ = fract(g2 * 6.5 + 0.18 * fine)
film = ramp(thick_, [(0, "#8d5aa0"), (0.14, "#3f62b4"), (0.28, "#2f9fb0"), (0.42, "#5cb46a"), (0.56, "#d3c24c"), (0.7, "#d8823e"), (0.84, "#c14f7a"), (1, "#8d5aa0")])
edge = warp(fbm(freq=4, octaves=6, gain=0.6, seed=86), by=f, amount=0.12)
on   = (edge - 0.33).smoothstep(0, 0.1)
sil  = (0.03 - abs(edge - 0.36)).smoothstep(0, 0.03)
grit = scatter(count=70, size=0.004, scale=(0.3, 1), rough=0.8, seed=87).height
col  = mix("#26282b", film, on * (0.15 + 0.7 * sheen) * (0.6 + 0.5 * fine))
col  = mix(mix(col, "#a9adb0", sil * 0.5), "#6b645a", grit.smoothstep(0.2, 0.5))
material(relief=0.004, tile_size=1, base=surface(albedo=col, roughness=0.04 + 0.05 * (1 - on) + 0.4 * grit, height=0.5 * fbm(freq=4, octaves=2, gain=0.3, seed=88) + 0.3 * grit))
