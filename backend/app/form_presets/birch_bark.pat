# Birch bark, 50 cm across: chalk-white skin with long dark lenticels, thin curls lifting to a peach layer below
curls = 0.35       # how much skin has curled away
soft = aniso_noise(scale=(3, 16), octaves=6, gain=0.62, seed=1)
lent = scatter(count=420, shape="line", size=0.035, scale=(0.15, 1), aspect=0.09, angle=0, angle_spread=6, evenness=0.2, value=(0.5, 1), rough=0.9, seed=2)
peel = peel_off(density=soft, amount=0.05 + 0.4 * curls, size=0.09, stretch=4, direction="x", curl=0.8, edges=0.5, rough=0.6, seed=3)
scar = scatter(count=7, shape="disc", size=0.07, scale=(0.5, 1), rough=0.9, evenness=0.4, profile="dome", seed=4)
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, cracks=0.2, seed=5)
fib  = aniso_noise(scale=(5, 200), octaves=4, gain=0.7, seed=6)
white = mix("#c9c4ba", "#efece4", 0.5 * soft + 0.5 * fib) * (0.7 + 0.6 * d.tone)
peach = mix("#b98562", "#dcb08a", fib)
skin = mix(mix(white, peach, peel.gone), "#7a6352", peel.edge * 0.6)
black = max(lent.height.smoothstep(0.1, 0.4), (scar.height + 0.5 * fib - 0.75).smoothstep(0, 0.2))
material(relief=0.006, tile_size=0.5, base=surface(albedo=mix(skin, "#2b2521", black * 0.92), roughness=0.66 + 0.18 * d.tone, height=0.5 + 0.22 * peel.height + 0.18 * lent.height + 0.25 * scar.height * fib + 0.06 * fib))
