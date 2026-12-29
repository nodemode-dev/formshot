# Football, stitched panels, 40 cm across: white hexagons round black panels, puffed leather-look plastic, sunken stitched seams, mud
mud  = 0.35        # mud and grass
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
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
@pixel(units=1, out="pad id black st")
def ball(x, y):
    e, hx, hy, u, v = hexa(x + 0.03, y + 0.03, 9, 10)
    c = (u - (v - v % 2) / 2 - v + 30) % 3
    an = atan2(hy, hx) * 6
    s = fract(an * 1.9)
    return sqrt(clamp(e / 0.2, 0, 1)) * 0.7 + 0.3 * clamp(e / 0.45, 0, 1), 1 + u + 9 * v, c < 0.5, smoothstep(e, 0.05, 0.03) * smoothstep(e, 0.005, 0.015) * (s > 0.4)
p    = ball()
r    = tile_random(p.id, seed=261).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=269)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=280)
g    = worley(scale=90, bend=0.5, seed=287).border.smoothstep(0, 0.3)
scr  = scratches(count=160, length=(0.01, 0.08), width=0.0013, angle_spread=180, curve=0.3, seed=296)
m    = ((1 - p.pad) * 0.4 + 0.6 * soft + 0.3 * fine - 0.86 + 0.4 * mud).smoothstep(0, 0.2)
col  = mix(mix("#dcdcd8", "#f0efec", 0.5 * r + 0.5 * g), mix("#232426", "#3b3d40", 0.5 * g + 0.5 * fine), p.black)
material(relief=0.018, tile_size=0.4, base=surface(albedo=(mix(mix(col * (1 - 0.3 * p.st), "#7d6a48", m * 0.75), "#8d8d89", scr * 0.4)) * (1 - 0.4 * vary * tile_random(p.id, seed=304).value),
    roughness=0.32 + 0.1 * fine + 0.4 * m, height=(p.pad + 0.02 * g - 0.03 * p.st + 0.015 * m) * (0.4 + 1.2 * depth)))
