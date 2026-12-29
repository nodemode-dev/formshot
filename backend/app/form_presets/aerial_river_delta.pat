# River delta from the air, 900 m across: bird-foot channels fanning out through green marsh lobes into silty blue sea
@helper
def spot(cx, cy, n, l):
    a, b = cx % (3 * n), cy % (3 * n)
    return (cx + 0.5 + 0.5 * (rnd(a, b, 11 + l) - 0.5)) / n, (cy + 0.5 + 0.5 * (rnd(a, b, 21 + l) - 0.5)) / n
@pixel(units=3, out="d big")
def fan(x, y):
    X = x + 0.16 * fbm(x, y, 0.6, 0.6, 32, 4) + 0.5 * noise(x, y, 1, 1, 34)
    Y = y + 0.16 * fbm(x, y, 0.6, 0.6, 33, 4)
    best, big = 9, 0
    for l, n in enumerate((1, 2, 4)):
        for j in range(-1, 2):
            for i in range(-1, 2):
                cx, cy = floor(X * n) + i, floor(Y * n) + j
                px, py = spot(cx, cy, n, l)
                if l == 0:
                    qx, qy = spot(cx + 1, cy, 1, 0)
                else:
                    qx, qy = spot(floor(cx / 2), floor(cy / 2), n / 2, l - 1)
                if l < 2 or rnd(cx % (3 * n), cy % (3 * n), 42 + l) < 0.8:
                    d, t = line(X, Y, px, py, qx, qy)
                    wd = 0.045 * 0.62 ** l * (0.4 + 0.6 * t)
                    if d - wd < best:
                        best, big = d - wd, wd
    return best, big
silt = 0.55        # brown silt drifting in the sea
c    = fan()
soft = fbm(freq=5, octaves=8, gain=0.66, seed=13)
sh   = c.d + 0.13 * (soft - 0.5)
land = sh.smoothstep(0.065, 0.052)
beach = (0.012 - abs(sh - 0.052)).smoothstep(0, 0.012)
riv  = c.d.smoothstep(0.004, -0.012)
lev  = (0.02 - abs(c.d - 0.015)).smoothstep(0, 0.02)
flow = vec2(fbm(freq=4, octaves=4, gain=0.55, seed=14) - 0.5, fbm(freq=4, octaves=4, gain=0.55, seed=15) - 0.5)
plu  = warp(sh.smoothstep(0.17, 0.045).blur(0.01), by=flow, amount=0.1) * (0.6 + 0.8 * warp(soft, by=flow, amount=0.12))
d    = fine_detail(size=0.015, specks=0.5, pits=0.4, seed=16)
gr   = palette(colors=[(0, "#4d5f34"), (0.4, "#647440"), (0.7, "#7d8450"), (1, "#3f5236")], size=0.08, speckle=0.5, seed=17) * (0.5 + d.tone)
gr   = mix(gr, "#3c5148", (soft - 0.6).smoothstep(0, 0.02) * 0.7)
gr   = mix(gr, "#6f7f4a", lev * 0.5)
sea  = ramp((plu * (0.5 + silt)).clamp(), [(0, "#234f66"), (0.35, "#3b7380"), (0.7, "#7d9583"), (1, "#a89f7a")])
wat  = max(1 - land, riv)
col  = mix(mix(sea, mix(gr, "#cbbd94", beach * 0.7), land), "#7f9490", riv)
material(relief=0.006, tile_size=900, base=surface(albedo=col, roughness=mix(0.92, 0.12, wat), height=0.3 + land * (0.35 + 0.15 * lev + 0.1 * soft + 0.08 * d.height) * (1 - riv)))
