# Mother of pearl, 8 cm across: milky nacre with whisper-fine growth contours, blush, mint and sky drifting over it, blister pearls
play = 0.6         # play of colour
flow = vec2(fbm(freq=2, octaves=3, gain=0.4, seed=2371) - 0.5, fbm(freq=2, octaves=3, gain=0.4, seed=2372) - 0.5)
hill = warp(fbm(freq=2, octaves=3, gain=0.4, seed=2373), by=flow, amount=0.2)
line = 0.5 + 0.5 * sin(hill * 6.2832 * 42)
wave_ = warp(fbm(freq=5, octaves=3, gain=0.45, seed=2374), by=flow, amount=0.3)
blis = scatter(count=26, evenness=0.4, size=0.05, scale=(0.2, 1), softness=1, profile="dome", rough=0.3, outline="natural", seed=2375).height
hue  = ramp((hill * 2.2 + wave_ * 1.4 + 0.3 * blis).fract(), [(0, "#e8a9bd"), (0.2, "#efd3a8"), (0.4, "#a9dcba"), (0.6, "#98c6e2"), (0.8, "#b8a3dc"), (1, "#e8a9bd")])
milk = mix("#d9d5cc", "#efece6", wave_)
fine = fbm(freq=60, octaves=4, gain=0.7, seed=2376)
col  = mix(milk, hue, play) * (0.85 + 0.15 * line)
material(relief=0.02, tile_size=0.08, base=surface(albedo=col, roughness=0.1 + 0.05 * line + 0.05 * fine, height=0.35 * hill + 0.02 * line + 0.45 * blis))
