# Blocked primer, guide coat, 70 cm across: grey body primer with black guide coat half sanded off, low spots still dark, sanding scratches, a rub-through
left = 0.45        # guide coat still to sand
hill = fbm(freq=4, octaves=3, gain=0.4, seed=662)
sand = scratches(count=2200, length=(0.05, 0.2), width=0.0012, angle=35, angle_spread=14, seed=669)
sand2 = scratches(count=1500, length=(0.05, 0.2), width=0.0012, angle=-40, angle_spread=14, seed=676)
peel = fbm(freq=50, octaves=3, gain=0.6, seed=683)
low  = (0.62 - hill + 0.5 * (peel - 0.5) - 0.31 + 0.3 * left).smoothstep(0, 0.3) * (1 - 0.55 * max(sand, sand2))
thru = (hill - 0.71 + 0.1 * (peel - 0.5)).smoothstep(0, 0.01)
ring_ = (hill - 0.69 + 0.1 * (peel - 0.5)).smoothstep(0, 0.01) * (1 - thru)
speck_ = scatter(count=2600, size=0.0025, scale=(0.2, 1), profile="flat", rough=0.6, outline="natural", seed=690).height * hill.smoothstep(0.6, 0.4)
fine = fbm(freq=110, octaves=3, gain=0.9, seed=697)
grey = mix("#8d9193", "#a9acac", 0.5 * fine + 0.5 * max(sand, sand2))
material(relief=0.002, tile_size=0.7, base=surface(albedo=mix(mix(mix(mix(grey, "#2b2b2d", max(low, 0.7 * speck_)), "#b06a45", ring_ * 0.8), "#c4bba2", thru), "#c9cbca", 0.18 * sand2), metallic=0, roughness=0.6 + 0.16 * fine + 0.1 * low, height=0.5 + 0.35 * hill - 0.05 * sand - 0.05 * sand2 + 0.05 * peel))
