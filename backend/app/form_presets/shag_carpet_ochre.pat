# Shag carpet, 40 cm across: long twisted strands in ochre and brown, combed by feet, dark at the root
combed = 0.8       # how far the strands lie over
p    = pile(count=30, kind="cut", lean=combed, angle=250, stray=0.7, clump=0.5, splay=0.8, fibres=10, twist=0.6, uneven=0.8, seed=1)
r    = tile_random(p.id, seed=2).value
hue  = ramp(r, [(0, "#a87b2c"), (0.4, "#c99a45"), (0.7, "#7f5a27"), (0.9, "#d9b872")])
col  = mix("#2c1d0c", hue * 1.25, p.tone) * (1 - 0.4 * p.gap)
material(relief=0.06, tile_size=0.4, base=surface(albedo=col, roughness=0.94, height=p.height))
