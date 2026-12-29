# Mountain ranges, 1000 m across: branching ridges and valleys with snow on the heights, bare rock, dark forest and rivers below
snow = 0.5         # how far down the snow lies
@pixel(units=1, out="h")
def peaks(x, y):
    X = x + 0.05 * noise(x, y, 0.3, 0.3, 131)
    Y = y + 0.05 * noise(x, y, 0.3, 0.3, 132)
    h, a, w, s = 0, 1, 1, 0.24
    for k in range(7):
        n = 1 - abs(noise(X, Y, s, s, 133 + k)) * 1.5
        n = max(n, 0) ** 1.7 * w
        h += a * n
        w = clamp(0.25 + n * 1.3, 0, 1)
        a *= 0.5
        s *= 0.5
        X += 0.004 * k * n
    return h / 1.75
t    = peaks()
h    = t
d    = fine_detail(size=0.012, specks=0.4, pits=0.3, seed=141)
cv   = curvature(h, radius=0.008, strength=14)
nse  = fbm(freq=14, octaves=6, gain=0.62, seed=142)
z    = h + 0.12 * (nse - 0.5)
sn   = (z - 0.75 + 0.5 * snow + 0.3 * (cv.concave - 0.3)).smoothstep(0, 0.06)
wood = (0.33 - z).smoothstep(0, 0.05)
riv  = (0.1 - h).smoothstep(0, 0.015)
rock = ramp(z, [(0.15, "#7f7a55"), (0.3, "#8c7f68"), (0.55, "#9a8f82"), (0.8, "#77726d")]) * (0.5 + 0.7 * d.tone + 0.35 * cv.convex)
col  = mix(rock, mix("#35492f", "#54683c", d.tint) * (0.6 + 0.7 * d.tone), wood)
col  = mix(mix(col, "#7f9a9c", riv), mix("#d5dfe8", "#f0f0ee", d.tone), sn)
material(relief=0.085, tile_size=1000, base=surface(albedo=col, roughness=0.9 - 0.25 * sn, height=h + 0.01 * d.height))
