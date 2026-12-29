# Venetian plaster, 1.2 m across: thin troweled coats of ochre-rose, burnished until the strokes show like marble
gloss = 0.6        # burnish
def stroke(n, size, seed):
    return scatter(count=n, shape="square", size=size, scale=(0.5, 1), aspect=0.5, angle_spread=360, value=(0, 1), profile="flat", rough=0.9, combine="max", seed=seed)
a    = stroke(130, 0.13, 1)
b    = stroke(200, 0.09, 2)
soft = fbm(freq=5, octaves=9, gain=0.66, seed=3)
line = max(edge_detect(a.height, width=0.002), edge_detect(b.height, width=0.002)).smoothstep(0.02, 0.4)
tone = 0.35 * a.height + 0.25 * b.height + 0.45 * soft
d    = fine_detail(size=0.02, specks=0.25, pits=0.12, seed=4)
col  = ramp(tone, [(0.15, "#a3674e"), (0.4, "#bd8568"), (0.65, "#d3a588"), (0.9, "#e4c2a6")]) * (0.8 + 0.4 * d.tone)
material(relief=0.0016, tile_size=1.2, base=surface(albedo=mix(col, "#8f543e", line * 0.25), roughness=0.5 - 0.34 * gloss + 0.16 * soft + 0.08 * line, height=0.5 + 0.12 * a.height + 0.1 * b.height + 0.12 * soft - 0.05 * line))
