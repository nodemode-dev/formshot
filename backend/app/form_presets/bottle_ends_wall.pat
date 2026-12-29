# Bottle wall, 80 cm across: round ends of green, brown, blue and clear bottles bedded in lime mortar, dimpled bases, embossed dots
rough_ = 0.5       # roughness of the mortar
depth = 0.5        # depth of the relief
@helper
def hexa(x, y, n, m):
    best, hu, hv, hx, hy = 9, 0, 0, 0, 0
    for k in range(3):
        j = floor(y * m) + k - 1
        s = x * n - 0.5 * (j % 2)
        px, py = s - floor(s) - 0.5, (y * m - j - 0.5) * 0.866
        if hypot(px, py) < best:
            best, hu, hv, hx, hy = hypot(px, py), floor(s) % n, j % m, px, py
    return 0.5 - max(abs(hx), abs(hx) * 0.5 + abs(hy) * 0.866), hx, hy, hu, hv
@pixel(units=1, out="glass id h_ d")
def ends(x, y):
    e, hx, hy, u, v = hexa(x, y, 8, 10)
    hy = hy * 0.92
    hx, hy = hx + 0.07 * (rnd(u, v, 903) - 0.5), hy + 0.07 * (rnd(u, v, 913) - 0.5)
    r = 0.36 + 0.07 * rnd(u, v, 923) + 0.004 * noise(x, y, 0.01, 0.01, 933)
    d = hypot(hx, hy) / r
    an = atan2(hy, hx)
    h = 0.55 + 0.35 * smoothstep(d, 1.0, 0.84) * smoothstep(d, 0.58, 0.74) - 0.3 * smoothstep(d, 0.66, 0.1) + 0.24 * smoothstep(d, 0.17, 0.05)
    h += 0.08 * smoothstep(abs(d - 0.83), 0.05, 0.02) * (fract(an * 4.77) > 0.5)
    return smoothstep(d, 1.02, 0.98), 1 + u + 8 * v, h, d
p    = ends()
hue  = ramp(tile_random(p.id, seed=943).value, [(0, "#3f7a3f"), (0.33, "#7d4a1c"), (0.55, "#b9d3c8"), (0.74, "#2f5f95"), (0.86, "#7fae5a"), (0.95, "#a83a2c")], interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=953)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=963)
grit = worley(scale=110, bend=0.6, seed=973).f1
sand = mix("#a59a86", "#d3c9b5", 0.4 * grit + 0.35 * soft + 0.25 * fine)
glow = p.d.smoothstep(0.8, 0.1)
material(relief=0.035, tile_size=0.8, base=surface(albedo=mix(sand, mix(hue * (0.55 + 0.5 * p.h_), hue + 0.12, glow * 0.6), p.glass),
    roughness=mix(0.93, 0.06 + 0.04 * soft, p.glass), height=(mix(0.62 + rough_ * (0.12 * grit + 0.12 * soft), p.h_, p.glass)) * (0.4 + 1.2 * depth)))
