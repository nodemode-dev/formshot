# Reed thatch, 1.2 m across: cut stalks laid downhill in thick coats, silver on top, gold where it is fresh
fresh = 0.35       # golden new straw
coat = fbm(freq=3, octaves=5, gain=0.55, seed=1)
a    = aniso_noise(scale=(190, 5), octaves=4, gain=0.8, seed=2)
b    = aniso_noise(scale=(90, 3), octaves=3, gain=0.6, seed=3)
st   = scratches(count=2600, length=(0.05, 0.2), width=0.003, angle=90, angle_spread=14, curve=0.15, depth=(0.4, 1), profile="round", seed=4)
sv   = scratches(count=1500, length=(0.03, 0.12), width=0.0035, angle=90, angle_spread=24, curve=0.2, depth=(0.4, 1), profile="round", seed=5)
step = tiles(count=(1, 6), gap=0, bevel=0, align="edge").uv.y
lip  = warp(step, amount=0.03, freq=12, octaves=5, seed=6)
stalk = max(st, sv)
tone = 0.4 * a + 0.2 * b + 0.45 * stalk
grey = ramp(tone, [(0.15, "#3a3128"), (0.4, "#786a55"), (0.65, "#a59676"), (0.9, "#cabd9c")])
gold = ramp(tone, [(0.15, "#4a3318"), (0.4, "#96713a"), (0.65, "#c9a259"), (0.9, "#e6cb8c")])
sel  = (fresh + 0.9 * (coat - 0.5) + 0.4 * (b - 0.5)).clamp()
deep = (lip - 0.9).smoothstep(0, 0.1)
material(relief=0.045, tile_size=1.2, base=surface(albedo=mix(grey, gold, sel) * (1 - 0.6 * deep), roughness=0.86, height=0.45 * lip * (1 - deep) + 0.22 * a + 0.3 * stalk))
