# Neon triangles, 2 m across: dark mirror floor cut into triangles, magenta and orange tubes along the edges, some panes filled with light
glow = 0.6         # brightness of the tubes
@pixel(units=8, out="d id g")
def tri(x, y):
    v = y
    j = floor(v)
    u = x - 0.5 * (v - j) - 0.5 * (j % 2) + (j % 2) * (v - j)
    b = v - j
    i = floor(u)
    a = u - i
    if j % 2 == 0:
        up = a + b > 1
        e = min(min(b, 1 - b), min(a, abs(1 - a)) )
        e = min(min(b, 1 - b), 9)
        a = x + 0.5 * b
        c = x - 0.5 * b
    else:
        a = x + 0.5 * (1 - b)
        c = x - 0.5 * (1 - b)
    e = min(b, 1 - b)
    fa, fc = a - floor(a), c - floor(c)
    e = min(e, min(min(fa, 1 - fa), min(fc, 1 - fc)) * 0.894)
    me = 1 + floor(a) % 8 + 8 * (floor(c) % 8) + 64 * (j % 8)
    return e, me, y / 8
s    = tri()
r, q = tile_random(s.id, seed=1281).value, tile_random(s.id, seed=1282).value
zone = fbm(freq=2, octaves=3, seed=1283)
soft = fbm(freq=5, octaves=7, gain=0.63, seed=1284)
fine = fbm(freq=80, octaves=3, gain=0.8, seed=1285)
tube = (0.035 - s.d).smoothstep(0, 0.02)
halo = (0.2 - s.d).smoothstep(0, 0.2).pow(2)
hue  = mix("#ff2f9a", "#ff9a2f", zone.smoothstep(0.42, 0.58))
on   = (q - 0.82).smoothstep(0, 0.001)
in_  = on * s.d.smoothstep(0.08, 0.1)
material(relief=0.01, tile_size=2.0, base=surface(albedo=mix(mix("#26252c", "#3a3842", 0.6 * r + 0.3 * fine), mix(hue, "#f0e0e4", tube * 0.6), max(tube, in_ * 0.5)), roughness=mix(0.08 + 0.25 * soft.smoothstep(0.45, 0.7), 0.4, tube), height=0.4 + 0.1 * r + 0.2 * tube, emissive=hue * (tube * 4 + halo * 0.6 + in_ * 0.9) * glow))
