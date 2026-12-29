# Owl butterfly wing, 8 cm across: staring eyes ringed in gold and black on finely rippled brown
gaze = 0.7         # brightness of the rings
@pixel(units=2, out="r id lx ly")
def eyes(x, y):
    best, me, lx, ly = 9, 0, 0, 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        u, v = i % 2, j % 2
        big = (u + v) % 2
        s = 0.27 + 0.17 * big
        dx, dy = (x - i - 0.5 - 0.1 * (rnd(u, v, 1931) - 0.5)) / s, (y - j - 0.5 - 0.1 * (rnd(u, v, 1932) - 0.5)) / s
        d = hypot(dx * 1.06, dy) 
        if d < best:
            best, me, lx, ly = d, 1 + u + 2 * v, dx, dy
    return best, me, lx, ly
e    = eyes()
scl  = fbm(freq=110, octaves=4, gain=0.9, seed=1941)
flow = vec2(fbm(freq=2, octaves=2, gain=0.4, seed=1942) - 0.5, fbm(freq=2, octaves=2, gain=0.4, seed=1943) - 0.5)
rip  = warp(aniso_noise(scale=(18, 64), octaves=3, gain=0.7, seed=1944), by=flow, amount=0.2)
wide = fbm(freq=2, octaves=4, gain=0.5, seed=1945)
base = mix(mix("#5a4028", "#a88a62", wide.smoothstep(0.3, 0.7)), "#2f241c", rip.smoothstep(0.5, 0.62) * 0.75)
d    = e.r + 0.05 * (scl - 0.5)
ring = ramp(d, [(0, "#2a2322"), (0.36, "#2a2322"), (0.4, "#5a3a22"), (0.62, "#8a5a2a"), (0.7, "#e0b34f"), (0.82, "#efd08a"), (0.86, "#28211f"), (1, "#28211f")])
@pixel(units=1, out="moon")
def shine(x, y, a=e.lx, b=e.ly):
    return smoothstep(hypot(a, b), 0.27, 0.24) * smoothstep(hypot(a - 0.09, b - 0.08), 0.24, 0.28)
moon = shine()
col  = mix(base, mix(ring * 0.75, ring, gaze), d.smoothstep(1.0, 0.96))
col  = mix(col, "#e8ecec", moon * d.smoothstep(0.42, 0.36))
material(relief=0.006, tile_size=0.08, base=surface(albedo=col * (0.75 + 0.4 * scl), roughness=0.8 - 0.25 * d.smoothstep(0.42, 0.36), height=0.4 * scl + 0.3 * rip + 0.2 * d.smoothstep(1, 0.8)))
