# Painted bark cloth, 80 cm across: panels of triangles, leaf crosses, bars and lozenges stamped in rust and black on beaten bark
fibrous = 0.6   # beaten fibres that show
stained = 0.3   # brown water stains
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@pixel(units=4, out="color")
def drawn(x, y):
    x, y = (x + 0.4) % 4, (y + 0.43) % 4
    i, j = floor(x), floor(y)
    n = (i + 2 * j) % 4
    px, py = x - i - 0.5, y - j - 0.5
    wob = 0.012 * noise(x, y, 0.15, 0.15, 611)
    c = "#cdb48a"
    K = "#7a3f24"
    e = 0.5 - max(abs(px), abs(py)) + wob
    if n == 0:
        u, v = near(px, 0.225), near(py, 0.225) 
        c = mix(c, K, ink(min(0.1 - v - 2 * abs(u) + wob, v + 0.1)))
    if n == 1:
        for A in (0.7854, 2.3562, 3.927, 5.4978):
            d, w = leaf(px, py, A, 0.56, 0.12)
            c = mix(c, "#2f2722", ink(d + wob))
            c = mix(c, "#cdb48a", ink(min(d - 0.02, 0.01 - abs(near(w, 0.045)))))
        c = mix(c, K, ink(0.07 - hypot(px, py)))
    if n == 2:
        c = mix(c, K, ink(0.035 - abs(near(px + wob, 0.15))))
        c = mix(c, "#2f2722", ink(0.05 - abs(near(py, 0.3)) + wob))
    if n == 3:
        m = abs(px) + abs(py) + wob
        c = mix(c, "#2f2722", ink(0.42 - m))
        c = mix(c, "#cdb48a", ink(0.33 - m))
        c = mix(c, K, ink(0.27 - m))
        c = mix(c, "#cdb48a", ink(0.12 - m))
        c = mix(c, "#2f2722", ink(0.06 - m))
    c = mix(c, "#cdb48a", ink(0.05 - e))
    c = mix(c, "#2f2722", ink(0.016 - e))
    c = mix(c, "#cdb48a", 0.55 * smoothstep(fbm(x, y, 0.4, 0.4, 612, 6, 0.65), 0.08, 0.4))
    return c
p    = drawn()
fib  = aniso_noise(scale=(16, 130), octaves=4, gain=0.8, seed=580)
fib2 = aniso_noise(scale=(120, 20), octaves=3, gain=0.8, seed=581)
felt = fbm(freq=60, octaves=5, gain=0.85, seed=582)
hill = fbm(freq=6, octaves=6, gain=0.6, seed=583)
stn  = warp(fbm(freq=4, octaves=6, gain=0.6, seed=584), amount=0.06, freq=4, seed=585).smoothstep(0.5, 0.75)
col  = p.color.blur(0.0012) * (0.66 + 0.3 * fib + 0.14 * fib2 + 0.16 * felt)
material(relief=0.006, tile_size=0.8, base=surface(albedo=mix(col, col * "#a87a48", stained * stn), roughness=0.9 - 0.08 * fib + 0.05 * felt, height=fibrous * (0.3 * fib + 0.16 * fib2 + 0.14 * felt) + 0.5 * hill))
