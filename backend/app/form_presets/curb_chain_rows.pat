# Gold curb chain, 8 cm across: rows of flattened oval links, each twisted a quarter and lying in the next, filed bright on top, darker between
@helper
def torus(dx, dy, ang, tilt, big, thin):
    u, v = dx * cos(ang) + dy * sin(ang), (dy * cos(ang) - dx * sin(ang)) / cos(tilt)
    r = max(hypot(u, v), 0.0001)
    g = hypot(u / r, v / r / cos(tilt))
    d = (r - big) / g / thin
    return v * sin(tilt) + thin * sqrt(max(1 - d * d, 0)) if abs(d) < 1 else -9

polish = 0.6       # polish of the flat tops
@pixel(units=4, out="height id flat_")
def form(x, y):
    x, y = x, (y + 0.37) % 4
    j = floor(y)
    s = 1 - 2 * (j % 2)
    v = y - j - 0.5
    best, me = 0, 0
    q = (x + 0.12) * 2 + 0.5 * (j % 2)
    i0 = floor(q)
    for k in range(5):
        i = i0 + k - 2
        u = (q - i - 0.5) / 2
        r = torus(u, v * 0.86, 0.7 * s, 0.55 * s, 0.36, 0.1)
        z = 0.42 + r * 0.9 + 0.3 * u
        if r > -5 and z > best:
            best, me = z, 1 + (i + 8) % 8 + 8 * j
    return min(best, 0.56) + 0.12 * max(best - 0.56, 0), me, smoothstep(best, 0.54, 0.57)
m    = form()
r    = tile_random(m.id, seed=181).value
on   = m.height.threshold(0.05)
fine = fbm(freq=90, octaves=3, gain=0.85, seed=188)
hair = scratches(count=700, length=(0.01, 0.06), width=0.0007, angle_spread=180, curve=0.2, seed=195)
low  = 1 - cavity(m.height, radius=0.015, strength=5)
soot = low.clamp() * (1 - m.flat_)
material(relief=0.13, tile_size=0.08, base=surface(albedo=mix("#2a2421", mix(mix("#dcab52", "#f6dc98", 0.4 * r + 0.3 * fine + 0.3 * m.flat_), "#a07838", soot * 0.8), on), metallic=on, roughness=mix(0.8, 0.22 - 0.16 * polish * m.flat_ + 0.1 * fine + 0.14 * hair + 0.2 * soot, on), height=m.height))
