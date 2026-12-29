# Heavy metalflake, 8 cm across: big square-cut flakes lying at every tilt in clear lacquer, gold, green and copper glints, bass-boat finish
flakes = 34        # flakes across the tile (20 to 60)
a    = worley(scale=flakes, metric="chebyshev", jitter=0.85, seed=737)
b    = worley(scale=flakes + 13, metric="chebyshev", jitter=0.85, seed=744)
r, s = tile_random(a.id, seed=751).value, tile_random(a.id, seed=758).value
q    = tile_random(b.id, seed=765).value
top  = (r - 0.4).threshold(0)
tone = mix(q * 0.6, 0.35 + 0.65 * s, top)
hue  = mix(q, r, top)
col  = ramp(hue, [(0, "#5f9a68"), (0.35, "#9cc070"), (0.55, "#d3b24a"), (0.78, "#d98a45"), (0.92, "#e8d9a0")], interpolation="constant")
rimx = a.edge.smoothstep(0.02, 0.1)
deep = fbm(freq=3, octaves=4, gain=0.5, seed=772)
material(relief=0.004, tile_size=0.08, base=surface(albedo=mix(col * (0.8 + 0.5 * tone), "#93a870", 0.6 * (1 - rimx)), metallic=1, roughness=0.08 + 0.22 * q, height=0.5 + 0.28 * tone * rimx + 0.05 * deep))
