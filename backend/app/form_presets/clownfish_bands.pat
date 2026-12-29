# Clownfish bands, 6 cm across: glowing orange with broad white bars edged in black, fine velvety scales
edge = 0.5         # width of the black edges
@pixel(units=40, out="height id a t e u v")
def scales(x, y):
    best, me, aa, tt, ee, uu, vv = 0, 0, 0, 0, 0, 0, 0
    for k in range(2):
        j = floor(y / 1.1765) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 40, j % 34
            dx, t = x - i - 0.5 - 0.5 * (j % 2), (y / 1.1765 - j) / 1.7
            w = 0.575 * sin(3.14159 * clamp(t, 0, 1)) ** 0.4
            e = w - abs(dx)
            if e > 0 and t < 1:
                z = 0.1 + 0.35 * t + 0.22 * smoothstep(e, 0, 0.2) + 0.0 * smoothstep(abs(dx), 0.12, 0.0) * smoothstep(t, 0, 0.3)
                if z > best:
                    best, me, aa, tt, ee = z, 1 + u + 40 * v, dx / w, t, e
                    uu, vv = (u + 0.5 + 0.5 * (j % 2)) / 40, (v + 0.85) / 34
    return best, me, aa, tt, ee, uu - floor(uu), vv - floor(vv)

s    = scales()
r    = tile_random(s.id, seed=1511).value
@pixel(units=1, out="white black")
def bars_(x, y, u=s.u, v=s.v):
    yy = v
    a = u + 0.05 * sin(6.2832 * yy) + 0.02 * noise(u, v, 0.2, 0.2, 1512)
    f = a * 2 - floor(a * 2)
    w = 0.13 + 0.05 * cos(6.2832 * yy + 1.0)
    d = abs(f - 0.5) - w
    return smoothstep(d, 0.01, -0.01), smoothstep(d, 0.03 + 0.09 * edge, 0.02 + 0.09 * edge)
b    = bars_()
org  = mix("#d9551a", "#f59a35", 0.55 * r + 0.4 * s.t)
col  = mix(mix(org, "#282529", b.black), mix("#d9dde0", "#f0eee8", r), b.white)
col  = col * (0.68 + 0.38 * s.e.smoothstep(0, 0.25))
fine = fbm(freq=90, octaves=4, gain=0.8, seed=1513)
material(relief=0.012, tile_size=0.06, base=surface(albedo=col, roughness=0.36 + 0.14 * fine, height=s.height))
