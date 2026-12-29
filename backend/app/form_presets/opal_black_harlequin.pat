# Black harlequin opal, 3 cm across: dark opal filled with a patchwork of flat colour flashes, red, green, blue and gold, each with its own fine stripes

fire = 0.7         # strength of the colours
w = worley(scale=9, bend=0.12, seed=2321)
v = worley(scale=17, bend=0.1, seed=2322)
some = fbm(freq=3, octaves=3, seed=2323) > 0.52
own = mix(tile_random(w.id, seed=2324).value, tile_random(v.id, seed=2325).value, some)
two = mix(tile_random(w.id, seed=2326).value, tile_random(v.id, seed=2327).value, some)
edge = mix(w.border, v.border, some)
stripe = 0.5 + 0.5 * sin(6.2832 * 40 * (gradient(freq=(1, 2)) * two + gradient(freq=(2, -1)) * (1 - two)))
d = fine_detail(size=0.03, specks=0.2, pits=0.01, seed=2328)
drift = fbm(freq=5, octaves=6, gain=0.6, seed=2329)
t = fract(own + 0.25 * (drift - 0.5))
hue = ramp(t, [(0, "#d8302a"), (0.14, "#ee7a24"), (0.26, "#e6cf3a"), (0.4, "#3fbf5a"), (0.56, "#1fa7a8"), (0.7, "#2a6fd6"), (0.85, "#6a3fc0"), (1, "#d8302a")])
lit = ((two - 0.2) * 1.4 + 0.5 * (drift - 0.5)).clamp() * edge.smoothstep(0, 0.09)
dark_ = mix("#1f2226", "#2c3640", drift)
glow = fire * lit * (0.72 + 0.28 * stripe)
stone = mix(dark_, hue, glow) * (0.82 + 0.36 * d.tone)
material(relief=0.0004, tile_size=0.03, base=surface(albedo=stone, roughness=0.05 + 0.04 * d.tone, height=0.5 + 0.06 * d.height, emissive=hue * glow * 0.12))
