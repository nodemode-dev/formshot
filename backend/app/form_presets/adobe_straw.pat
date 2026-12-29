# Adobe plaster, 1 m across: red earth smoothed by hand, chopped straw glinting through, shrinkage cracks and finger dips
straw = 0.5        # chopped straw in the mix
hand = scatter(count=150, size=0.05, scale=(0.4, 1), softness=1, evenness=0.4, rough=0.4, seed=1)
soft = fbm(freq=5, octaves=8, gain=0.66, seed=2)
s1   = scratches(count=int(900 * straw), length=(0.008, 0.045), width=0.0022, angle_spread=180, curve=0.3, profile="round", breakup=0.1, seed=3)
crk  = fractures(mode="network", scale=6, width=0.003, wiggle=0.6, branches=0.8, seed=4).depth
d    = fine_detail(size=0.02, specks=0.5, pits=0.4, seed=5)
earth = palette(colors=[(0, "#9a5f3f"), (0.4, "#b1744e"), (0.75, "#c48c63"), (1, "#875035")], size=0.14, speckle=0.4, seed=6) * (0.5 + d.tone)
col  = mix(mix(earth, "#dcbf85", s1.smoothstep(0.3, 0.6) * 0.8), "#54301f", crk.smoothstep(0.2, 0.6) * 0.7)
material(relief=0.014, tile_size=1.0, base=surface(albedo=col, roughness=0.94, height=0.35 * soft - 0.2 * hand.height + 0.07 * s1 - 0.35 * crk + 0.12 * d.height + 0.3))
