# Brass and tortoiseshell marquetry, 50 cm across: engraved brass scrolls with leafy edges in clouded red-brown shell, ebony lines round each panel
shine = 0.6  # how freshly the brass was polished
red   = 0.3  # red under the shell
@pixel(units=2, out="d frame vein")
def scroll(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    q = 0.5 - max(abs(a - 0.5), abs(b - 0.5))
    a, b = 0.5 - abs(a - 0.5), 0.5 - abs(b - 0.5)
    best, vein = 9, 0
    for k in range(3):
        cx, cy, R, s = 0.34, 0.31, 0.2, 1
        if k == 1:
            cx, cy, R, s = 0.17, 0.16, 0.1, -1
        if k == 2:
            cx, cy, R, s = 0.5, 0.08, 0.075, 1
        dx, dy = a - cx, b - cy
        r = hypot(dx, dy)
        t_ = atan2(dy, dx) / 6.28319 * s + 0.15 * k
        if r < R * 1.25:
            u = log(max(r, 0.002) / R) / 0.8 + t_
            f = u - round(u)
            w = 0.17 + 0.13 * abs(sin(t_ * 31)) * smoothstep(r / R, 0.2, 0.6)
            c = (abs(f) - w) * r * 0.8
            if c < best:
                best, vein = c, smoothstep(abs(f), 0.03, 0.01)
    best = min(best, abs(q - 0.045) - 0.009)
    best = min(best, hypot(a - 0.5, b - 0.5) - 0.035)
    return best, smoothstep(q, 0.026, 0.023), vein
f    = scroll()
metal = f.d.smoothstep(0.002, -0.002) * (1 - f.frame)
cloud = warp(fbm(freq=7, octaves=4, gain=0.5, seed=6730), amount=0.06, freq=6, octaves=3, seed=2416)
shell = mix(ramp(cloud, [(0.35, "#2b1510"), (0.55, "#5e2714"), (0.75, "#a35a26")]), ramp(cloud, [(0.35, "#3a120d"), (0.55, "#7d1f13"), (0.75, "#b84122")]), red)
hair = scratches(count=2500, length=(0.01, 0.05), width=0.0007, angle_spread=360, seed=302)
tarn = fbm(freq=8, octaves=6, gain=0.65, seed=2891).smoothstep(0.4, 0.75) * (1 - shine)
brass = mix("#f0d088", "#b08c50", tarn * 0.8) * (0.9 + 0.12 * hair) * (1 - 0.45 * f.vein)
material(relief=0.0004, tile_size=0.5, base=surface(albedo=mix(mix(shell, "#26201d", f.frame), brass, metal), roughness=mix(0.14 + 0.05 * cloud, 0.2 + 0.25 * tarn + 0.1 * hair + 0.2 * f.vein, metal), height=0.5 + 0.06 * metal - 0.07 * f.vein * metal, metallic=metal))
