# Sprayed popcorn ceiling, 40 cm across: soft blobs of all sizes on flat board, yellowed a little, cobweb grey in the gaps
yellowed = 0.3     # nicotine and age
a    = scatter(count=1100, size=0.013, scale=(0.35, 1), evenness=0.55, softness=1, rough=0.7, seed=1)
b    = scatter(count=3800, size=0.0055, scale=(0.35, 1), evenness=0.4, softness=1, rough=0.7, seed=2)
fine = fbm(freq=100, octaves=5, gain=0.9, seed=3)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=4)
h    = max(a.height.pow(0.6), 0.5 * b.height)
col  = mix("#c4c1b8", "#efece4", h.smoothstep(0, 0.6) * 0.7 + 0.3 * fine)
col  = mix(col, col * "#e8cf9a", yellowed * (0.5 + soft))
material(relief=0.018, tile_size=0.4, base=surface(albedo=col, roughness=0.94, height=0.85 * h + 0.1 * fine))
