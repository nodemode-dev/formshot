# Strand woven bamboo, 80 cm across: crushed bamboo threads pressed into dense boards, tiger streaks of straw and caramel
streaks= 0.6  # contrast of the streaks
worn  = 0.3  # scuffed lacquer
b    = planks(count=(1, 6), length_var=0.6, gap=0.0014, bevel=0.002, height_var=0.03, wear=0.05, seed=5492)
r    = tile_random(b.id, seed=1958).value
a1   = aniso_noise(scale=(7, 110), octaves=3, gain=0.65, seed=496)
a2   = aniso_noise(scale=(10, 90), octaves=3, gain=0.65, seed=7913)
pick = tile_random(b.id, seed=2819).value.threshold(0.5)
st   = warp(mix(a1, offset(a2, shift=(0.37, 0.21)), pick), amount=0.004, freq=9, octaves=2, seed=6941)
bit  = scatter(count=3500, shape="line", size=0.05, scale=(0.3, 1), aspect=0.03, angle=0, angle_spread=5, value=(0, 1), rough=0.8, seed=1727)
c    = tile_random(bit.id, seed=5248).value
walk = fbm(freq=4, octaves=7, gain=0.62, seed=8158).smoothstep(0.45, 0.75) * worn
t    = (0.5 + (st - 0.5) * (0.8 + 1.8 * streaks) + 0.55 * (c - 0.5) * bit.height.smoothstep(0, 0.2)).clamp()
wood = ramp(t, [(0.05, "#5f3a1c"), (0.3, "#94622f"), (0.6, "#c79752"), (0.9, "#e4c486")]) * (0.9 + 0.2 * r)
material(relief=0.0008, tile_size=0.8, base=surface(albedo=mix(mix(wood, "#c2ab87", walk * 0.5), "#2a1a0f", b.gap), roughness=0.24 + 0.35 * walk + 0.06 * t, height=0.7 * b.height + 0.06 * t - 0.04 * walk))
