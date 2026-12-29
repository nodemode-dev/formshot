# Sunspots, 1000 m across: black umbras fringed by combed fiery filaments on a grainy orange sun, bridges and small pores
@pixel(units=3, out="pen um fil")
def spot(x, y):
    pen, um, fil = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 3, gy % 3
            dx = x - gx - 0.5 - 0.7 * (rnd(a, b, 274) - 0.5)
            dy = y - gy - 0.5 - 0.7 * (rnd(a, b, 275) - 0.5)
            q, w = rnd(a, b, 276), rnd(a, b, 277)
            t = 0.0 + 6.283 * (rnd(a, b, 278) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 3
            s = (0.13 + 0.2 * q) if w > 0.3 else 0.05
            n = 0.22 * s * 4 * fbm(x, y, 0.4, 0.4, 271, 4)
            e = (r + n * 0.6) / s
            if e < 2.6:
                c, d2 = u / (r + 0.01), v / (r + 0.01)
                fi = noise(c * 0.5 + a + 0.05 * r, d2 * 0.5 + b, 0.035, 0.035, 272) + 0.5 * noise(c * 0.5 + a, d2 * 0.5 + b + 0.1 * r, 0.015, 0.015, 273)
                pen = max(pen, smoothstep(e + 0.4 * fi, 2.3, 2.0))
                um = max(um, smoothstep(e + 0.3 * fi, 1.05, 0.85))
                fil = fi if e < 2.5 else fil
    return pen, um, fil
heat = 0.6         # brightness of the glow
s    = spot()
a    = worley(scale=40, bend=0.35, seed=281)
q    = tile_random(a.id, seed=282).value
gran = a.border.smoothstep(0, 0.25) * (0.7 + 0.3 * q)
big  = warp(fbm(freq=5, octaves=6, gain=0.6, mode="ridged", seed=283), amount=0.05, freq=4, octaves=3, seed=284)
fila = (0.5 + 0.55 * s.fil).clamp()
v    = mix(0.55 + 0.32 * gran + 0.14 * (big - 0.5), 0.22 + 0.5 * fila, s.pen)
v    = mix(v, 0.03 + 0.05 * gran, s.um)
col  = ramp(v, [(0, "#2a1a16"), (0.2, "#6a2a12"), (0.45, "#b9561c"), (0.7, "#e2902e"), (0.95, "#f0c86a")])
em   = ramp(v, [(0, "#050000"), (0.2, "#3a0a02"), (0.45, "#b03a08"), (0.75, "#ff8a20"), (1, "#ffd070")])
material(relief=0.018, tile_size=1000, base=surface(albedo=col, roughness=0.9, height=v * 0.8 + 0.15 * s.pen * fila, emissive=em * (0.3 + 1.5 * heat)))
