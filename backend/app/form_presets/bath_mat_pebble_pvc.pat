# Bath mat, clear pebbles, 30 cm across: non-slip vinyl mat of joined oval bubbles in sea blue, small drain holes, soap film
soap = 0.4         # soap film
depth = 0.5        # depth of the relief
w    = worley(scale=9, jitter=0.75, bend=0, seed=94)
r    = tile_random(w.id, seed=105).value
peb  = (1 - (w.f1 * 1.25).pow(2.2)).clamp() * w.border.smoothstep(0, 0.12)
hole = scatter(density=(0.05 - w.border).smoothstep(0, 0.03), count=500, evenness=0.3, size=0.009, scale=(0.7, 1), profile="flat", rough=0.1, seed=112).height.smoothstep(0.2, 0.5)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=121)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=129)
film = (0.6 * soft + 0.4 * fine - 0.7 + 0.35 * soap).smoothstep(0, 0.2)
bub  = scatter(count=400, size=0.004, scale=(0.2, 1), softness=1, seed=140)
col  = mix("#3f93b8", "#a9dcea", 0.55 * peb.pow(0.6) + 0.2 * r + 0.2 * soft)
material(relief=0.028, tile_size=0.3, base=surface(albedo=mix(mix(mix(col, "#e6f0f1", film * 0.45), "#cfeaf0", bub.height * 0.4), "#1d3e4c", hole),
    roughness=0.1 + 0.4 * film + 0.05 * fine, height=(0.12 + 0.8 * peb.pow(0.6) + 0.05 * r - 0.12 * hole) * (0.4 + 1.2 * depth)))
