# Three-tab asphalt shingles, 1.6 m across: suburban roof felt with narrow slots between square tabs, slate-blue and grey mineral granules, curling corners
worn = 0.35        # granules washed off
curl = 0.35        # lifted corners
@pixel(units=6, out="h1 id e")
def lay(x, y):
    x, y = (x + 0.4) % 6, (y + 0.35) % 6
    r = y * 1.3333333
    j = floor(r)
    f = r - j
    u = x + 0.5 * (j % 2)
    i = floor(u)
    a = u - i
    s = min(a, 1 - a)
    slot = smoothstep(s, 0.012, 0.022) 
    lift = smoothstep(s, 0.22, 0.02) * smoothstep(f, 0.6, 1) * rnd(i % 6, j, 3)
    return (0.25 + 0.45 * f + 0.5 * curl * lift) * (0.2 + 0.8 * slot), 1 + i % 6 + 6 * j, min(s, (1 - f) * 0.75)
w    = lay()
g    = aggregate(size=0.0045, smallest=0.002, amount=0.95, large=0.5, proud=0.8, seed=1571)
own  = tile_random(w.id, seed=1572).value
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1573)
bl   = fbm(freq=34, octaves=4, gain=0.7, seed=1574)
gr   = tile_random(g.id, seed=1575).value
wall = ramp((0.62 * gr + 0.5 * (own - 0.5) + 0.35 * (bl - 0.5) + 0.2).clamp(), [(0, "#33383f"), (0.25, "#535b65"), (0.5, "#76808a"), (0.75, "#a2a8ab"), (1, "#474c52")]) * (0.6 + 0.5 * g.height)
lost = (soft + 0.25 * bl + 0.25 * w.e.smoothstep(0.08, 0.0) - 1.0 + 0.55 * worn).smoothstep(0, 0.08)
wall = mix(wall, "#2d2c2b" * (0.7 + 0.6 * bl), 0.9 * lost * (gr - 0.25).smoothstep(0, 0.1))
wall = wall * (0.4 + 0.6 * w.e.smoothstep(0.004, 0.02))
material(relief=0.012, tile_size=1.6, base=surface(albedo=wall, roughness=0.95, height=w.h1 + 0.22 * g.height * (1 - 0.7 * lost)))
