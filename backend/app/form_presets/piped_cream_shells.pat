# Piped cream shells, 15 cm across: rows of whipped cream shells from a star nozzle, each tail tucked under the next ridged swell
ridge = 0.5        # depth of the nozzle ridges
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id rib")
def shells(x, y):
    i = floor(x)
    a = x - i - 0.5
    best, me, rb = 0, 0, 0
    for k in range(3):
        v = y * 1.25 + 0.5 * (i % 2)
        j = floor(v) + k - 1
        t = v - j
        if t > -0.45 and t < 1.35:
            w = 0.48 * sqrt(max(1 - ((t - 0.28) / 0.66) ** 2, 0)) if t < 0.28 else 0.48 * (1 - 0.82 * smoothstep(t, 0.2, 1.3))
            s = a / max(w, 0.01)
            if abs(s) < 1:
                q = 0.5 + 0.5 * cos(asin(s) * 7)
                h = 0.12 + 0.75 * sqrt(1 - s * s) * (w / 0.48) + 0.18 * (0.6 - t) + 0.16 * q * (w / 0.48)
                if h > best:
                    best, me, rb = h, 1 + i + 4 * (j % 5), q
    return best, me, rb
p    = shells()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=637)
vein = aniso_noise(scale=(90, 8), octaves=3, gain=0.6, seed=646)
air  = scatter(count=500, size=0.0028, scale=(0.3, 1), softness=1, seed=654)
material(relief=0.042, tile_size=0.15, base=surface(albedo=(mix("#c9b28c", mix("#dbc9a4", "#f0ece0", 0.5 * p.rib + 0.3 * p.height + 0.3 * vein), p.height.smoothstep(0, 0.4))) * (1 - 0.4 * vary * tile_random(p.id, seed=665).value),
    roughness=0.4 + 0.12 * soft, height=(p.height + 0.32 * ridge * p.rib + 0.012 * vein - 0.02 * air.height) * (0.4 + 1.2 * depth)))
