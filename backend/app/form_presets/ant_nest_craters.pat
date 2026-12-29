# Ant hills in bare soil, 60 cm across: little craters of carried pellets round dark nest holes, joined by worn ant roads
@pixel(units=4, out="h hole heap")
def nest(x, y):
    h, hole, heap = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.6 * (rnd(a, b, 253) - 0.5)
            dy = y - gy - 0.5 - 0.6 * (rnd(a, b, 254) - 0.5)
            q, w = rnd(a, b, 255), rnd(a, b, 256)
            t = 0.0 + 6.283 * (rnd(a, b, 257) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            if w > 0.25:
                rad = 0.2 + 0.2 * q
                d = r + 0.04 * fbm(x, y, 0.25, 0.25, 251)
                h = max(h, smoothstep(d, rad, rad * 0.42) * smoothstep(d, 0.02, rad * 0.36) * (0.5 + 0.5 * q))
                hole = max(hole, smoothstep(d, 0.055, 0.035))
                heap = max(heap, smoothstep(d, rad * 1.12, rad * 0.8))
    return h, hole, heap
n    = nest()
busy = 0.5         # pellets strewn around the nests
soft = fbm(freq=5, octaves=7, gain=0.62, seed=258)
road = warp(fbm(freq=3, octaves=2, gain=0.3, mode="ridged", seed=259), amount=0.02, freq=9, octaves=3, seed=260).smoothstep(0.93, 0.98)
g    = rocks(density=max(n.heap, 0.12 + 0.45 * busy * soft), size=0.0085, smallest=0.004, large=0.5, amount=1, patchy=0.1, chunky=0.9, rough=0.5, rounding=0.8, seed=261)
q    = tile_random(g.id, seed=262).value
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, cracks=0.3, seed=263)
on   = 1 - g.ground
soil = palette(colors=[(0, "#7c6248"), (0.5, "#8f7356"), (1, "#69523b")], size=0.15, seed=264) * (0.5 + d.tone)
soil = mix(soil, "#a58a69", road * 0.6)
pel  = ramp(q, ["#a07f58", "#b9966c", "#8a6a48", "#c7a87e"]) * (0.7 + 0.45 * g.height)
h    = 0.25 * soft - 0.06 * road + 0.6 * n.h + 0.13 * g.height * on - 0.45 * n.hole + 0.03 * d.height
material(relief=0.075, tile_size=0.6, base=surface(albedo=mix(mix(soil, pel, on), "#26201b", n.hole * 0.95), roughness=0.95, height=h))
