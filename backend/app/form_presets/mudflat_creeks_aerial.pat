# Mudflat creeks, 400 m across: winding tidal channels branching into shiny grey mud and salt marsh at low tide, from the air
@helper
def spot(cx, cy, n, l):
    a, b = cx % (3 * n), cy % (3 * n)
    return (cx + 0.5 + 0.5 * (rnd(a, b, 231 + l) - 0.5)) / n, (cy + 0.5 + 0.5 * (rnd(a, b, 241 + l) - 0.5)) / n
@pixel(units=3, out="d big")
def creek(x, y):
    X = x + 0.24 * fbm(x, y, 0.6, 0.6, 252, 4) + 0.7 * noise(x, y, 1, 1, 254)
    Y = y + 0.24 * fbm(x, y, 0.6, 0.6, 253, 4)
    best, big = 9, 0
    for l, n in enumerate((1, 2, 4, 8)):
        for j in range(-1, 2):
            for i in range(-1, 2):
                cx, cy = floor(X * n) + i, floor(Y * n) + j
                px, py = spot(cx, cy, n, l)
                if l == 0:
                    qx, qy = spot(cx, cy + 1, 1, 0)
                else:
                    qx, qy = spot(floor(cx / 2), floor(cy / 2), n / 2, l - 1)
                if l < 3 or rnd(cx % (3 * n), cy % (3 * n), 262 + l) < 0.8:
                    d, t = line(X, Y, px, py, qx, qy)
                    wd = 0.12 * 0.5 ** l * (0.25 + 0.75 * t)
                    if d - wd < best:
                        best, big = d - wd, wd
    return best, big
marsh = 0.5        # how much salt marsh has grown
c    = creek()
ch   = c.d.smoothstep(0.015, -0.03)
wat  = c.d.smoothstep(-0.03, -0.045)
bank = c.d.smoothstep(0, 0.16)
soft = fbm(freq=5, octaves=8, gain=0.66, seed=233)
veg  = (soft + 0.35 * bank - 0.85 + 0.42 * marsh).smoothstep(0, 0.06)
d    = fine_detail(size=0.015, specks=0.4, pits=0.4, seed=234)
rip  = warp(waves(shape="sine", freq=(14, 41)), amount=0.05, freq=5, octaves=3, seed=235)
mud  = palette(colors=[(0, "#7d7468"), (0.5, "#91887a"), (1, "#6a6257")], size=0.15, seed=236) * (0.7 + 0.5 * d.tone + 0.12 * rip)
grn  = palette(colors=[(0, "#6a6b3a"), (0.4, "#7f7c48"), (0.75, "#58603a"), (1, "#8d6f52")], size=0.08, speckle=0.5, seed=237) * (0.5 + d.tone)
col  = mix(mix(mix(mud, "#a79d8d", bank * 0.35), grn, veg), "#5d5a4f", ch * 0.7)
col  = mix(col, "#7f8f92", wat)
film = (1 - veg) * (0.55 - soft).smoothstep(0, 0.12)
material(relief=0.018, tile_size=400, base=surface(albedo=col, roughness=mix(mix(0.92, 0.3, max(film, ch * 0.7)), 0.05, wat), height=max(0.55 + 0.14 * veg + 0.1 * soft - 0.55 * ch * (0.4 + 4 * c.big) + 0.05 * d.height, 0.28)))
