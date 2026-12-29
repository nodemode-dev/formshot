# Starship hull, 4 m across: plates of many sizes in two greys, inset seams, hatches, tiny lit ports, scorch streaks
lights = 0.5       # brightness of the ports
@pixel(units=16, out="height id port seam")
def hull(x, y):
    bx, by = floor(x / 4), floor(y / 4)
    fx, fy = x - 4 * bx, y - 4 * by
    x0, y0, w, h, me = 0, 0, 4, 4, 1 + bx + 4 * by
    for k in range(3):
        c = 0.35 + 0.3 * rnd(me, k, 3)
        c = floor(c * 8) / 8
        if w >= h:
            if fx - x0 < w * c:
                w, me = w * c, me * 2 + 17
            else:
                x0, w, me = x0 + w * c, w * (1 - c), me * 2 + 118
        else:
            if fy - y0 < h * c:
                h, me = h * c, me * 2 + 31
            else:
                y0, h, me = y0 + h * c, h * (1 - c), me * 2 + 73
    px, py = fx - x0, fy - y0
    e = min(min(px, w - px), min(py, h - py))
    lv = rnd(me, 1, 5)
    z = smoothstep(e, 0.03, 0.06) * (0.55 + 0.35 * lv)
    if rnd(me, 2, 5) > 0.7:
        z -= 0.14 * smoothstep(e, 0.16, 0.19)
    if rnd(me, 3, 5) > 0.75:
        q = px * 6
        z += 0.1 * smoothstep(abs(q - floor(q) - 0.5), 0.2, 0.3) * smoothstep(e, 0.2, 0.22)
    p = 0
    if rnd(me, 4, 5) > 0.72:
        gx, gy = px * 5, py * 5
        on = rnd(floor(gx) + 40 * me, floor(gy), 6) > 0.45
        p = smoothstep(max(abs(gx - floor(gx) - 0.5) * 0.7, abs(gy - floor(gy) - 0.5)), 0.2, 0.15) * on * smoothstep(e, 0.18, 0.2)
    return z, me, p, smoothstep(e, 0.05, 0.02)
s    = hull()
r    = tile_random(s.id, seed=1).value
soft = fbm(freq=5, octaves=8, gain=0.67, seed=2)
d    = fine_detail(id=s.id, size=0.02, specks=0.3, pits=0.15, seed=3)
burn = aniso_noise(scale=(4, 34), octaves=5, gain=0.65, seed=4).smoothstep(0.58, 0.8)
col  = ramp(r, [(0, "#8d9297"), (0.35, "#a5a9ac"), (0.65, "#777c82"), (0.9, "#9c6a4a")], interpolation="constant") * (0.7 + 0.45 * d.tone + 0.15 * soft)
col  = mix(mix(col, "#3f3d3c", burn * 0.45), "#26282b", s.seam * 0.8)
glow = mix("#ffd9a0", "#a8d8ff", (r - 0.5).smoothstep(0, 0.01))
material(relief=0.014, tile_size=4.0, base=surface(albedo=mix(col, "#e8dcc4", s.port), roughness=0.44 + 0.16 * d.tone + 0.15 * burn, height=s.height - 0.06 * s.port + 0.01 * d.height, emissive=glow * s.port * lights * 6))
