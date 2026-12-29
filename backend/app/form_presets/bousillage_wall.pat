# Bousillage wall, 1.3 m across: Louisiana clay and moss infill moulded round rungs between leaning posts, dried, cracked and hairy with fibre
fibre = 0.6        # hairs of moss in the clay
dry = 0.5          # drying cracks
@pixel(units=8, out="v id post")
def lay(x, y):
    q = x - 4 * round(x / 4) + 0.10 * fbm(x, y, 1.5, 4, 3, 4)
    if abs(q) < 0.55:
        return 1 - (q / 0.55) ** 2, 1 + round(x / 4) % 2, 1
    b = y * 1.25 + 0.25 * fbm(x, y, 2, 1, 9, 4) + 0.3 * rnd(floor(x / 4), 1, 2)
    b = b + 0.35 * abs(sin(3.14159265 * x / 4))
    j = floor(b)
    return b - j, 10 + (j + 20) % 10 + 20 * floor(x / 4), 0
w    = lay()
d    = fine_detail(id=w.id, size=0.03, specks=0.4, pits=0.5, cracks=0.4, seed=822)
own  = tile_random(w.id, seed=823).value
hair = scatter(count=4200, shape="line", size=0.022, aspect=0.02, scale=(0.4, 1), seed=824).height * w.post.blur(0.002).smoothstep(0.6, 0.2)
crk  = fractures(mode="network", scale=9, width=0.006, wiggle=0.8, branches=0.8, seed=825).depth * dry
loaf = (w.v.smoothstep(0, 0.35) * w.v.smoothstep(1, 0.72)).pow(0.6)
grain = aniso_noise(scale=(90, 3), octaves=5, gain=0.7, seed=826)
clay = mix("#8e7a5c", "#b09a78", own) * (0.45 + 1.05 * d.tone) * (0.55 + 0.5 * loaf)
clay = mix(clay, "#4c4234", max(0.8 * crk, (hair - 0.75 + 0.5 * fibre).smoothstep(0, 0.1) * 0.65))
wood = ramp(grain, ["#4b4035", "#75675a", "#9a8d7d"]) * (0.6 + 0.8 * d.tone) * (0.5 + 0.5 * w.v)
wall = mix(clay, wood, w.post)
material(relief=0.05, tile_size=1.3, base=surface(albedo=wall, roughness=0.95, height=mix(0.65 * loaf + 0.12 * d.height + 0.05 * hair - 0.25 * crk, 0.35 + 0.6 * w.v.pow(0.5) + 0.12 * grain, w.post)))
