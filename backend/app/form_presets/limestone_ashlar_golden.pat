# Golden limestone ashlar, 2 m across: sawn blocks with tooled margins, chisel lines, shell bits, honeycombed by weather
decay = 0.35       # honeycomb decay
t    = ashlar(count=(3, 7), course_var=0.4, length_var=0.4, gap=0.003, bevel=0.003, height_var=0.08, wear=0.35, seed=1)
r    = tile_random(t.id, seed=2).value
d    = fine_detail(id=t.id, size=0.04, specks=0.55, pits=0.35, seed=3)
tool = waves(shape="sine", freq=(56, 24)) * fbm(freq=20, octaves=5, gain=0.65, seed=4).smoothstep(0.35, 0.6)
soft = fbm(freq=4, octaves=8, gain=0.65, seed=5)
hc   = worley(scale=60, bend=0.6, seed=6)
eat  = (soft + 0.25 * (r - 0.5) - 0.78 + 0.45 * decay).smoothstep(0, 0.1) * (1 - hc.f1).clamp().smoothstep(0.3, 0.8)
face = t.height.smoothstep(0.1, 0.5)
stone = palette(id=t.id, colors=[(0, "#c49c5f"), (0.4, "#d6b47a"), (0.75, "#b48a50"), (1, "#e2c997")], size=0.18, speckle=0.35, seed=7) * (0.5 + d.tone)
mort = mix("#b3a486", "#d3c6a9", d.tint)
material(relief=0.012, tile_size=2.0, base=surface(albedo=mix(mort, mix(stone, "#7d5f38", eat * 0.55), face), roughness=0.9, height=0.7 * t.height + 0.07 * tool * face + 0.08 * d.height - 0.4 * eat))
