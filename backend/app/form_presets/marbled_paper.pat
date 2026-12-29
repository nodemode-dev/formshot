# Marbled endpaper, 30 cm across: combed feathers of ink in red, blue, cream and gold
combs = 6          # passes of the comb (3 to 10)
@pixel(units=1, out="t")
def comb(x, y):
    a = abs((x * combs) - floor(x * combs) - 0.5) * 2
    s = 0.16 * (1 - 2 * a ** 0.6) * 0.5
    b = abs((x * combs * 2 + 0.25) - floor(x * combs * 2 + 0.25) - 0.5) * 2
    s += 0.05 * (1 - 2 * b ** 0.6)
    v = y + s + 0.03 * noise(x, y, 0.2, 0.2, 2) + 0.012 * fbm(x, y, 0.08, 0.08, 3)
    t = v * 7
    return t - floor(t)
t    = comb()
vein = warp(t.t, amount=0.004, freq=30, octaves=3, seed=1)
col  = ramp(vein, [(0, "#1f2f5c"), (0.17, "#e9dcc0"), (0.23, "#a02c2a"), (0.42, "#d9a441"), (0.48, "#e9dcc0"), (0.55, "#2f6a78"), (0.74, "#1c1b20"), (0.79, "#e9dcc0"), (0.86, "#a02c2a")], interpolation="constant")
spot = scatter(count=170, size=0.006, scale=(0.3, 1), profile="flat", seed=2)
fine = fbm(freq=128, octaves=4, gain=0.95, seed=3)
material(relief=0.0008, tile_size=0.3, base=surface(albedo=mix(col, "#e9dcc0", spot.height * 0.8) * (0.85 + 0.25 * fine), roughness=0.5 + 0.12 * fine, height=0.5 + 0.3 * fine))
