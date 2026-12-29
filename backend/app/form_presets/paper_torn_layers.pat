# Torn paper layers, 30 cm across: sheets of coloured paper torn by hand and laid over each other, fuzzy white torn edges
torn = 0.5         # width of the white torn edge
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height rim id")
def layers(x, y):
    top, rm, me = 0, 0, 0
    for k in range(7):
        c = (k + 0.5) / 7
        d = y - c - 0.075 * noise(x, y, 0.4, 1, 5 + k) - 0.02 * fbm(x, y, 0.09, 0.09, 25 + k, 5, 0.65)
        d -= round(d)
        if d > 0 and d < 0.36:
            h = 0.9 - d * 2.3
            if h > top:
                w = 0.012 + 0.022 * torn * (0.5 + 0.7 * noise(x, y, 0.06, 0.06, 60 + k))
                top, rm, me = h, smoothstep(d, w + 0.004, w - 0.004), k + 1
    return top, rm, me
p    = layers()
fine = fbm(freq=110, octaves=4, gain=0.9, seed=684)
fib  = scratches(count=3000, length=(0.004, 0.016), width=0.0009, angle_spread=180, curve=0.5, seed=695)
hue  = ramp(tile_random(p.id, seed=702).value, [(0, "#2f6d7d"), (0.17, "#e2a23b"), (0.34, "#d9583f"), (0.5, "#ecd9b8"), (0.66, "#3d4d68"), (0.82, "#7da88f")], interpolation="constant")
material(relief=0.012, tile_size=0.3, base=surface(albedo=(mix(hue * (0.86 + 0.2 * fine + 0.06 * fib), mix("#e2ded5", "#f0eee8", fine), p.rim)) * (1 - 0.4 * vary * tile_random(p.id, seed=711).value),
    roughness=0.84 + 0.1 * fine, height=(p.height + 0.03 * fine + p.rim * (0.05 * fib - 0.04)) * (0.4 + 1.2 * depth)))
