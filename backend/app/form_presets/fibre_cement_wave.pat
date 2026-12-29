# Old fibre-cement sheets, 2 m across: shallow waves, grey fibre skin gone furry, black lichen and orange specks
lichen_ = 0.45     # lichen cover
wave = waves(shape="sine", freq=(11, 0))
d    = fine_detail(size=0.02, specks=0.5, pits=0.5, seed=1)
fib  = scratches(count=4000, length=(0.004, 0.02), width=0.0009, angle_spread=180, curve=0.6, seed=2)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=3)
a    = colonies(density=0.4 + 0.6 * wave, size=0.05, levels=4, amount=0.06 + 0.4 * lichen_, lobes=0.8, edge=0.9, porosity=0.35, seed=4)
o    = colonies(size=0.022, amount=0.05, form="rosette", lobes=0.6, seed=5)
lap  = tiles(count=(1, 2), gap=0, bevel=0, align="edge").uv.y
step = lap.smoothstep(0.0, 0.006) * (1 - 0.6 * lap)
grey = mix("#85847e", "#aeada5", 0.5 * d.tone + 0.3 * soft + 0.2 * fib)
col  = mix(mix(grey, mix("#33332e", "#58584f", a.interior), a.mask * 0.85), "#c48a35", o.mask * 0.75)
material(relief=0.026, tile_size=2.0, base=surface(albedo=col, roughness=0.93, height=0.75 * wave + 0.16 * step + 0.04 * d.height + 0.03 * a.mask))
