# Stepping stones in raked gravel, 2.2 m across: flat dark garden stones crossing pale gravel combed in lines that part around every stone, Japanese garden
rake = 0.6         # depth of the raked lines
moss = 0.3         # moss round the stones
@pixel(units=12, out="e id wav")
def lay(x, y):
    best, me = -9, 0
    pts = [(2.2, 1.2, 1.35), (4.9, 3.5, 1.15), (3.2, 6.1, 1.3), (6.0, 8.2, 1.2), (3.9, 10.5, 1.05), (9.6, 5.6, 0.95)]
    far = 99
    for i, (cx, cy, r) in enumerate(pts):
        dx, dy = x - cx, y - cy
        dx, dy = dx - 12 * round(dx / 12), dy - 12 * round(dy / 12)
        a = atan2(dy, dx)
        q = r * (1 + 0.13 * sin(2 * a + 5 * rnd(i, 1, 3)) + 0.09 * sin(3 * a + 7 * rnd(i, 2, 3)) + 0.05 * sin(5 * a + 6 * rnd(i, 3, 3)))
        e = q - hypot(dx, dy)
        if e > best:
            best, me = e, i + 1
    t = -best
    k = smoothstep(t, 1.15, 0.95)
    v = mix(x * 3, t * 3.0 + 0.5, k)
    seam = smoothstep(abs(t - 1.05), 0.10, 0.02)
    return best + 0.05 * fbm(x, y, 0.8, 0.8, 5), me, (0.5 + 0.5 * cos(6.2831853 * v)) * (1 - seam)
w    = lay()
own  = tile_random(w.id, seed=2091).value
p    = rocks(size=0.0065, smallest=0.003, large=0.6, amount=0.95, patchy=0.1, chunky=0.5, rough=0.2, rounding=0.5, seed=2092)
grav = ramp(tile_random(p.id, seed=2093).value, ["#b8b1a3", "#d2ccbf", "#a39d91", "#e0dacd", "#8f8b84"]) * (0.6 + 0.5 * p.height) * (0.8 + 0.25 * w.wav)
sp   = broken_plates(size=0.10, smallest=0.006, stretch=1.4, tilt=0.5, amount=0.5, worn=0.4, seed=2094)
d    = fine_detail(id=w.id, size=0.03, specks=0.4, pits=0.3, seed=2095)
soft = fbm(freq=7, octaves=9, gain=0.68, seed=2096)
on   = w.e.smoothstep(0, 0.04)
rock = mix("#55595b", "#777871", 0.5 * own + 0.5 * soft) * (0.5 + d.tone) * (0.8 + 0.4 * sp.height)
grow = ((0.28 - abs(w.e)).smoothstep(0, 0.3) * 0.6 + soft - 1.0 + 0.6 * moss).smoothstep(0, 0.08)
fuzz = fbm(freq=120, octaves=4, gain=0.95, seed=2097)
wall = mix(mix(grav, rock, on), mix("#43551f", "#8c9e46", fuzz), 0.92 * grow)
material(relief=0.03, tile_size=2.2, base=surface(albedo=wall, roughness=mix(0.92, 0.72, on), height=mix(0.12 * p.height + 0.30 * rake * w.wav, 0.55 + 0.35 * w.e.smoothstep(0, 0.35) + 0.12 * sp.height + 0.02 * d.height, on) + 0.06 * grow * fuzz))
