# Lacewood, 50 cm across: thousands of small brown lozenges in a pale pink net, the rays of a silky oak
net   = 0.6  # how pale the net is
fib  = aniso_noise(scale=(200, 6), octaves=4, gain=0.7, seed=5197)

c    = worley(scale=60, stretch=3, along="y", bend=0.45, seed=8555)
r    = tile_random(c.id, seed=3777).value
big  = fbm(freq=4, octaves=4, gain=0.5, seed=1352)
lens = c.border.smoothstep(0.05 + 0.1 * net, 0.32) * (0.55 + 0.6 * r)
body = ramp((0.6 * lens + 0.25 * fib + 0.25 * big).clamp(), [(0.1, "#d3a184"), (0.4, "#b67556"), (0.7, "#8c4a33"), (1, "#6a3324")])
material(relief=0.0006, tile_size=0.5, base=surface(albedo=body, roughness=0.3 + 0.14 * lens, height=0.5 + 0.12 * lens + 0.08 * fib))
