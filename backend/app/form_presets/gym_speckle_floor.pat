# Recycled rubber floor, 40 cm across: black crumb pressed with flecks of blue, grey and red
flecks = 0.2       # share of coloured crumb
w    = worley(scale=58, bend=0.45, seed=1)
v    = worley(scale=120, bend=0.45, seed=2)
r, s = tile_random(w.id, seed=3).value, tile_random(v.id, seed=4).value
hue  = tile_random(w.id, seed=5).value
fine = fbm(freq=128, octaves=4, gain=0.95, seed=6)
black = mix("#262628", "#3c3c3f", 0.5 * s + 0.5 * fine)
fleck = ramp(hue, [(0, "#3d6fa3"), (0.45, "#9a9da0"), (0.8, "#b0463c")], interpolation="constant") * (0.75 + 0.5 * fine)
on   = (r - 1 + flecks).smoothstep(0, 0.005) * w.border.smoothstep(0.02, 0.08)
gap  = (0.06 - w.border).smoothstep(0, 0.06)
material(relief=0.0035, tile_size=0.4, base=surface(albedo=mix(black, fleck, on), roughness=0.84 + 0.08 * fine, height=0.5 + 0.18 * r + 0.12 * s - 0.35 * gap + 0.14 * fine))
