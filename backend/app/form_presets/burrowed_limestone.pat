# Tapestry limestone, 80 cm across: cream limestone mottled with brown branching burrows that weave through it like a carpet

burrows = 0.55     # how much of it is burrowed
a = warp(fbm(freq=4, octaves=2, gain=0.4, mode="ridged", seed=771), amount=0.05, freq=8, octaves=3, seed=772)
b = warp(fbm(freq=8, octaves=2, gain=0.4, mode="ridged", seed=773), amount=0.02, freq=18, octaves=3, seed=774)
frill = fbm(freq=48, octaves=5, gain=0.7, seed=775)
where = fbm(freq=3, octaves=4, seed=776)
net = max(a, 0.93 * b) + 0.18 * (frill - 0.5) + 0.3 * (where - 0.5)
tube = (net - 0.98 + 0.36 * burrows).smoothstep(0, 0.03)
core = (net - 0.92 + 0.36 * burrows).smoothstep(0.05, 0.22)
shell = scatter(count=130, shape="leaf", size=0.02, scale=(0.3, 1), aspect=0.35, seed=777)
d = fine_detail(size=0.02, specks=0.6, pits=0.3, seed=778)
cream = palette(colors=[(0, "#d8ccb2"), (0.5, "#e3d9c3"), (0.85, "#cbbd9f")], size=0.1, seed=779)
brown = mix("#a98556", "#7f5f3c", core)
stone = mix(mix(cream, brown, tube), "#f0e9da", 0.6 * (shell > 0.3)) * (0.62 + 0.76 * d.tone)
material(relief=0.0025, tile_size=0.8, base=surface(albedo=stone, roughness=0.55 + 0.15 * d.tone + 0.1 * tube, height=0.5 + 0.12 * d.height - 0.08 * tube))
