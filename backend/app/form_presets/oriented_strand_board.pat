# Oriented strand board, 1 m across: broad wood strands pressed every which way, amber resin and dark edges
strands = 0.6      # how clearly single strands stand out
def coat(n, size, seed):
    return scatter(count=n, shape="square", size=size, scale=(0.45, 1), aspect=0.28, angle_spread=360, value=(0.2, 1), profile="flat", rough=0.8, seed=seed)
a    = coat(900, 0.05, 1)
b    = coat(700, 0.045, 2)
pick = a.height.threshold(0.45)
me   = mix_id(b.id, a.id, pick)
v    = mix(b.uv.y, a.uv.y, pick)
r, s = tile_random(me, seed=3).value, tile_random(me, seed=4).value
fib  = 0.5 + 0.5 * sin(v * (18 + 22 * s) + 5 * r + 3 * fbm(freq=20, octaves=4, seed=5))
d    = fine_detail(id=me, size=0.02, specks=0.35, pits=0.2, seed=6)
lvl  = mix(b.height * 0.45, a.height, pick)
edge = edge_detect(lvl, width=0.003).smoothstep(0.05, 0.4)
wood = ramp(r, [(0, "#9a6a35"), (0.3, "#bd8d50"), (0.6, "#d3aa6e"), (0.85, "#e3c793"), (1, "#a77640")]) * (0.62 + 0.18 * fib + 0.55 * d.tone)
material(relief=0.0016, tile_size=1.0, base=surface(albedo=mix(wood, "#5a3818", edge * strands), roughness=0.5 + 0.16 * d.tone + 0.12 * s, height=0.5 + 0.35 * lvl + 0.04 * fib + 0.1 * d.height))
