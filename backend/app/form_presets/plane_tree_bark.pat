# Plane tree bark, 80 cm across: smooth camouflage of olive, cream and grey where thin plates have dropped off one after another
fresh = 0.4        # share of fresh cream patches
def coat(size, amount, seed):
    return colonies(size=size, levels=3, amount=amount, lobes=0.7, edge=0.25, rim_width=0.004, form="patch", stretch=2, direction="y", seed=seed)
a    = coat(0.2, 0.55, 1)
b    = coat(0.14, 0.2 + 0.4 * fresh, 2)
c    = coat(0.1, 0.22, 3)
soft = fbm(freq=10, octaves=7, gain=0.65, seed=4)
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, seed=5)
old  = mix("#6e6a5c", "#8a8674", soft)
mid  = mix("#7f8455", "#a3a673", soft)
new  = mix("#cfc49a", "#e6deb9", soft)
last = mix("#8b7358", "#a68e6c", soft)
col  = mix(mix(mix(old, mid, a.mask), new, b.mask), last, c.mask) * (0.6 + 0.8 * d.tone)
step = 0.75 - 0.18 * a.mask - 0.16 * b.mask + 0.1 * c.mask
rim  = max(a.rim, max(b.rim, c.rim))
material(relief=0.006, tile_size=0.8, base=surface(albedo=mix(col, "#4e4a3c", rim * 0.35), roughness=0.7 + 0.12 * d.tone, height=step + 0.1 * d.height + 0.08 * soft))
