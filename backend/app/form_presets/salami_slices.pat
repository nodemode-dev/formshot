# Salami, 25 cm across: overlapping slices, fat in white grains through dark red meat, peppercorns, powdery rind
fat  = 0.42        # share of fat
@pixel(units=4, out="height id r on")
def slices(x, y):
    best, me, rr = 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = (i + 4) % 4, (j + 4) % 4
            px, py = x - i - 0.5 - 0.4 * (rnd(u, v, 1) - 0.5), y - j - 0.5 - 0.4 * (rnd(u, v, 2) - 0.5)
            r = hypot(px, py * (0.95 + 0.1 * rnd(u, v, 4))) / (0.68 + 0.05 * noise(x, y, 0.5, 0.5, 6))
            if r < 1:
                h = 0.12 + 0.72 * rnd(u, v, 5) + 0.08 * smoothstep(r, 1, 0.95)
                if h > best:
                    best, me, rr = h, 1 + u + 4 * v, r
    return best, me, rr, best > 0
s    = slices()
w    = worley(scale=48, bend=0.8, seed=1)
v    = worley(scale=90, bend=0.8, seed=2)
ra, rb = tile_random(w.id, seed=3).value, tile_random(v.id, seed=4).value
white = max((fat - ra).smoothstep(0, 0.02) * w.border.smoothstep(0.02, 0.07), (0.6 * fat - rb).smoothstep(0, 0.02) * v.border.smoothstep(0.02, 0.08))
pep  = scatter(count=170, size=0.006, scale=(0.4, 1), rough=0.8, profile="flat", seed=5)
fine = fbm(freq=70, octaves=5, gain=0.78, seed=6)
meat = mix("#6e1a1c", "#a8393a", fine)
col  = mix(mix(meat, mix("#e2c9b8", "#f5e6d8", fine), white), "#1f1815", pep * 0.85)
rind = s.r.smoothstep(0.95, 0.975)
material(relief=0.024, tile_size=0.25, base=surface(albedo=mix("#3f1214", mix(col, "#d3c4ad", rind), s.on), roughness=0.3 + 0.14 * fine + 0.4 * rind, height=s.height + 0.025 * white + 0.012 * fine))
