# Potholed road, 3.2 m across: holes broken through the asphalt down to gravel and old setts, crumbling rims, grey puddle mud
broken = 0.5       # size of the holes
wet = 0.4          # water standing in them
f    = warp(fbm(freq=3, octaves=4, gain=0.5, seed=1951), amount=0.03, freq=9, octaves=5, seed=1952)
h0   = f - 0.80 + 0.35 * broken
hole = h0.smoothstep(0, 0.008)
rim  = h0.smoothstep(-0.05, 0) * (1 - hole)
deep = h0.smoothstep(0, 0.12)
crk  = fractures(mode="network", scale=8, width=0.005, branches=0.6, seed=1953).depth * h0.smoothstep(-0.10, -0.02)
k    = crack_open(crk, width=0.004, crumb=0.004, reach=0.04, web=0.7, seed=1954)
cloud = fbm(freq=18, octaves=6, gain=0.65, seed=1955)
soft = fbm(freq=3, octaves=9, gain=0.66, seed=1956)
raw  = (0.5 * soft + 0.8 * cloud - 0.15).clamp()
a    = aggregate(size=0.0042, smallest=0.00105, amount=1, large=0.4, proud=1, rough=0.8, expose=0.35 + 0.65 * raw, gone=k.gone * (1 - hole), seed=1957)
fine = fine_detail(size=0.04, specks=0.35, pits=0.15, seed=1958)
rock = ramp(tile_random(a.id, seed=1959).value, [(0, "#55534f"), (0.333, "#7b7770"), (0.667, "#9b958a"), (1, "#66625d")])
wall = mix("#33312f", rock, a.stone * (0.45 + 0.55 * raw)) * (0.55 + 0.9 * fine.tone) * (0.8 + 0.4 * soft) * (1 - 0.6 * a.hole)
p    = rocks(size=0.017, smallest=0.004, large=0.3, amount=0.95, chunky=0.6, rough=0.4, rounding=0.3, seed=1961)
grav = ramp(tile_random(p.id, seed=1962).value, ["#77705f", "#978d79", "#b2a78f", "#6a655c"]) * (0.5 + fine.tone) * (0.55 + 0.6 * p.height)
grav = mix(grav, "#7e7058", p.ground * 0.7)
pond = (deep - 0.55 - 0.35 * p.height + 0.4 * wet).smoothstep(0, 0.03) * hole
wall = mix(wall * (1 + 0.25 * rim), grav, hole)
wall = mix(wall, "#4b4438", 0.85 * pond)
material(relief=0.022, tile_size=3.2, base=surface(albedo=wall, roughness=mix(0.92, 0.06, pond), height=mix(0.95 + 0.3 * (a.height - 0.6) - 0.10 * rim, 0.62 - 0.35 * deep + 0.45 * p.height * (1 - pond), hole)))
