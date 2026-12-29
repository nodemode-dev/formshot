# Wood ants' nest, 25 cm across: a mound of spruce needles, bud scales, resin crumbs and twig ends piled up by ants, criss-cross and springy

resin = 0.4        # golden crumbs of resin
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
a    = debris(size=0.05, smallest=0.02, wide=0.045, amount=2, small=0.7, split=0.1, chips=0.02, bend=0.35, torn=0.3, chipped=0.1, patchy=0.1, seed=5501)
b    = debris(size=0.085, smallest=0.03, wide=0.055, amount=0.5, small=0.4, split=0.2, chips=0.12, bend=0.3, torn=0.9, ground=a.height, seed=5502)
sc   = scatter(count=240, shape="chip", size=0.013, scale=(0.3, 1), seed=5503)
r, s = tile_random(a.id, seed=5504).value, tile_random(b.id, seed=5505).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.2, seed=5506)
need = ramp(r, [(0, "#4a2f1e"), (0.3, "#754a2a"), (0.6, "#9a6a3a"), (0.85, "#b98c55"), (0.93, "#6f7a45"), (1, "#5a4632")]) * (0.55 + 0.75 * d.tone)
twig = mix("#5a4a3c", "#9a8468", s) * (0.55 + 0.5 * b.grain + 0.3 * d.tone)
gold = tile_random(sc.id, seed=5507).value
crum = mix("#7a5232", mix("#c98a2c", "#e3bd62", d.tone), (resin - gold).smoothstep(-0.01, 0.01))
on   = sc.height.smoothstep(0.04, 0.12) * (0.4 + 0.4 * resin - tile_random(sc.id, seed=5508).value * 0.5).smoothstep(-0.02, 0.02)
col  = mix(mix(mix("#2a1c13", need, a.cover), twig, b.cover * 0.95), crum, on)
material(relief=0.032 * (0.5 + depth), tile_size=0.25, base=surface(albedo=col, roughness=mix(0.75, 0.35, on * (resin - gold).smoothstep(-0.01, 0.01)), height=0.55 * a.height + 0.55 * b.height * b.cover + 0.2 * sc.height * on), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
