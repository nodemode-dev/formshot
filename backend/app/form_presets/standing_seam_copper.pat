# Standing-seam copper, 2.4 m across: brown sheets going green in runs, folded seams, soft oil-canning between
age  = 0.55        # how far the green has come
@pixel(units=5, out="id near")
def bay(x, y):
    return 1 + floor(x), min(x - floor(x), floor(x) + 1 - x)
b    = bay()
rib  = b.near.smoothstep(0.045, 0.025)
r    = tile_random(b.id, seed=1).value
can  = fbm(freq=5, octaves=3, gain=0.45, seed=2)
soft = fbm(freq=5, octaves=9, gain=0.68, seed=3)
run  = aniso_noise(scale=(70, 4), octaves=5, gain=0.68, seed=4)
green = (0.5 * soft + 0.4 * run + 0.12 * (r - 0.5) + 0.2 * b.near.smoothstep(0.12, 0.03) - 0.72 + 0.5 * age).smoothstep(0, 0.16)
d    = fine_detail(size=0.02, specks=0.35, pits=0.15, seed=5)
brown = mix("#6b4632", "#936246", 0.5 * soft + 0.5 * d.tone)
verd = palette(colors=[(0, "#5f9684"), (0.5, "#7db3a0"), (1, "#a3cbbb")], size=0.08, seed=6) * (0.6 + 0.8 * d.tone)
material(relief=0.028, tile_size=2.4, base=surface(albedo=mix(brown, verd, green), roughness=0.46 + 0.4 * green, height=0.25 * can + 0.7 * rib + 0.03 * d.height))
