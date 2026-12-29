# Cast bronze, 40 cm across: chocolate patina over a wax-modelled surface, thumb strokes, rubbed gold on the ridges
rub_ = 0.45        # gold where hands have rubbed
flow = fbm(freq=5, octaves=4, gain=0.5, seed=1)
thumb = scatter(count=60, shape="disc", size=0.1, scale=(0.4, 1), softness=1, evenness=0.5, rough=0.4, seed=2)
tool = scratches(count=160, length=(0.03, 0.12), width=0.006, width_var=0.5, angle_spread=140, curve=0.4, profile="round", seed=3)
h    = 0.5 * flow + 0.4 * thumb.height * (0.6 + 0.4 * thumb.uv.x) - 0.18 * tool
d    = fine_detail(size=0.02, specks=0.35, pits=0.25, seed=4)
c    = curvature(h, radius=0.03, strength=14)
top  = (c.convex + 0.4 * h - 0.75 + 0.5 * rub_).smoothstep(0, 0.35)
pat  = palette(colors=[(0, "#3b2a1f"), (0.5, "#523a29"), (0.8, "#3f4236"), (1, "#6a4a30")], size=0.1, seed=5) * (0.5 + d.tone)
gold = mix("#b98752", "#dfb67d", d.tone)
shine = (top + 0.25 * (d.tone - 0.5)).threshold(0.55)
material(relief=0.03, tile_size=0.4, base=surface(albedo=mix(pat, gold, shine), metallic=shine, roughness=mix(0.46 + 0.14 * d.tone, 0.26 + 0.1 * d.tone, shine), height=h + 0.03 * d.height))
