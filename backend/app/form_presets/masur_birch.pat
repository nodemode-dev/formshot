# Karelian birch, 30 cm across: marbled cream veneer with brown commas and hooks floating in every direction
hooks = 0.55  # how many brown hooks
flow = vec2(fbm(freq=6, octaves=3, seed=8087) - 0.5, fbm(freq=6, octaves=3, seed=249) - 0.5)
silk = warp(aniso_noise(scale=(150, 9), octaves=4, gain=0.72, seed=9003), by=flow, amount=0.09)
wave = warp(fbm(freq=9, octaves=3, gain=0.5, seed=8718), by=flow, amount=0.09)
a    = scatter(count=int(140 + 420 * hooks), shape="leaf", size=0.026, scale=(0.3, 1), aspect=0.3, angle=90, angle_spread=100, profile="dome", rough=0.9, seed=7504)
b    = scatter(count=int(300 + 700 * hooks), shape="line", size=0.012, scale=(0.3, 1), aspect=0.25, angle=90, angle_spread=140, profile="dome", rough=0.9, seed=7322)
hook = warp(max(a.height, 0.8 * b.height), amount=0.012, freq=16, octaves=2, seed=4052).smoothstep(0.12, 0.4)
glow = warp(a.height.blur(0.008), amount=0.012, freq=16, octaves=2, seed=435).smoothstep(0.02, 0.3)
wood = ramp((0.45 * silk + 0.65 * wave - 0.05).clamp(), [(0.2, "#c99b62"), (0.45, "#dfbb84"), (0.75, "#f0dbb1")])
wood = mix(mix(wood, "#b8793f", glow * 0.5), "#5b331b", hook * 0.88)
material(relief=0.0005, tile_size=0.3, base=surface(albedo=wood, roughness=0.16 + 0.1 * silk, height=0.5 + 0.12 * wave + 0.05 * silk))
