# Loose silver glitter in clear glue, 8 cm across: hexagon flakes lying at every angle, some pink and blue
colour_ = 0.35     # share of coloured flakes
f    = scatter(count=5000, shape="chip", size=0.009, scale=(0.6, 1), aspect=0.9, value=(0.1, 1), profile="flat", rough=0, seed=1)
g    = scatter(count=5000, shape="chip", size=0.009, scale=(0.6, 1), aspect=0.9, value=(0.1, 1), profile="flat", rough=0, seed=2)
top  = f.height.threshold(0.35)
who  = mix_id(g.id, f.id, top)
r, s, a, b = tile_random(who, seed=3).value, tile_random(who, seed=4).value, tile_random(who, seed=5).value, tile_random(who, seed=6).value
ux, uy = mix(g.uv.x, f.uv.x, top), mix(g.uv.y, f.uv.y, top)
h    = mix(0.35 * g.height, 0.4 + 0.4 * f.height, top)
col  = mix(mix("#b9bcc2", "#f1f2f4", r), ramp(a, [(0, "#e3a3c4"), (0.4, "#9fc3ea"), (0.75, "#cdb5ee")], interpolation="constant"), (colour_ - s).smoothstep(0, 0.01))
material(relief=0.012, tile_size=0.08, base=surface(albedo=col, metallic=1, roughness=0.12 + 0.2 * b, height=h + 0.16 * (ux * (a - 0.5) + uy * (r - 0.5))))
