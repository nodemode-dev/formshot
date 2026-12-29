# Bird's-eye maple, 40 cm across: small round eyes scattered over creamy silk, the fine grain bending round each one
eyes  = 0.55  # how many eyes
polish= 0.6  # polish
@pixel(units=12, out="line eye halo")
def figure(x, y):
    push, eye, halo = 0, 0, 0
    for m in range(-1, 2):
        for n in range(-1, 2):
            i, j = floor(x) + m, floor(y) + n
            u, v = i % 12, j % 12
            if rnd(u, v, 211) < 0.35 + 0.6 * eyes + 0.35 * noise(i + 0.5, j + 0.5, 5, 5, 212):
                dx, dy = x - i - rnd(u, v, 213), (y - j - rnd(u, v, 214)) * 0.8
                s = 0.12 + 0.1 * rnd(u, v, 215)
                d = hypot(dx, dy) * (1 + 0.25 * noise(x, y, 0.3, 0.3, 216))
                push += dx * 1.5 * exp(-d * d / s / s / 5)
                eye = max(eye, smoothstep(d, s, s * 0.35))
                halo = max(halo, smoothstep(abs(d - s * 1.1), s * 0.55, 0))
    q = x - push
    line = 0.5 + 0.5 * fbm(q, y, 0.35, 9, 217, 6, 0.75)
    return line, eye, halo
f    = figure()
soft = fbm(freq=5, octaves=6, gain=0.6, seed=8191)
d    = fine_detail(size=0.012, specks=0.15, pits=0.1, seed=1689)
wood = ramp(f.line, [(0.1, "#c09363"), (0.5, "#dcb98a"), (0.9, "#ebd2aa")]) * (0.84 + 0.2 * soft) * (0.85 + 0.3 * d.tone)
wood = mix(mix(wood, "#f0dcb8", f.halo * 0.55), "#6f4022", f.eye * 0.85)
material(relief=0.0006, tile_size=0.4, base=surface(albedo=wood, roughness=0.42 - 0.24 * polish + 0.08 * f.line - 0.05 * f.halo, height=0.5 + 0.1 * f.line - 0.18 * f.eye + 0.14 * f.halo))
