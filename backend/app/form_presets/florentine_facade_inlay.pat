# Green and white marble panels, 3 m across: Romanesque front of white marble with frames, lozenges and round-arched panels let in in deep green serpentine

stain = 0.4        # weather stains
@pixel(units=6, out="ink id edge")
def front(x, y):
    i, j = floor(x / 2), floor(y / 3)
    px, py = x - 2 * i - 1, y - 3 * j - 1.5
    c = (i + 9) % 3 + 3 * ((j + 4) % 2)
    a = -box(px, py, 0.92, 1.42)
    ink, e = 0, abs(a)
    b1 = -box(px, py, 0.78, 1.28)
    if a > 0 and b1 < 0:
        ink = 1
    e = min(e, abs(b1))
    if (i + j + 8) % 2 == 0:
        z = 1 - (abs(px) / 0.6 + abs(py) / 1.05)
        z = z * 0.52
        if z > 0 and z < 0.11:
            ink = 1
        e = min(e, min(abs(z), abs(z - 0.11)))
        r = hypot(px, py) - 0.17
        if r < 0:
            ink = 1
        e = min(e, abs(r))
    else:
        r = hypot(px, py + 0.45) if py < -0.45 else abs(px)
        lim = 0.6 - r
        lim = min(lim, 1.1 - py)
        if lim > 0 and lim < 0.12:
            ink = 1
        e = min(e, min(abs(lim), abs(lim - 0.12)))
        l2 = min(0.32 - r, 0.82 - py)
        if l2 > 0:
            ink = 1
        e = min(e, abs(l2))
    piece = c * 40 + floor((py + 1.5) / 0.75) * 2 + (px > 0) + 20 * ink
    return ink, 1 + piece, smoothstep(e, 0.004, 0.016)
f = front()
flow = vec2(fbm(freq=3, octaves=5, seed=1591) - 0.5, fbm(freq=3, octaves=5, seed=1592) - 0.5)
vein = warp(fbm(freq=4, octaves=8, gain=0.58, mode="ridged", seed=1593), by=flow, amount=0.2)
cloud = fbm(freq=11, octaves=7, gain=0.64, seed=1594)
own = tile_random(f.id, seed=1596).value
d = fine_detail(id=f.id, size=0.015, specks=0.4, pits=0.12, seed=1597)
net = fractures(mode="network", scale=22, width=0.0018, wiggle=0.7, branches=0.8, seed=1598).depth
white = mix(mix("#d6cfc0", "#e9e4d9", own), "#a7a59f", 0.65 * vein.smoothstep(0.6, 0.97))
green = mix(mix("#24382f", "#3f5c4b", own * 0.6 + 0.4 * cloud), "#8fae97", 0.6 * net)
stone = mix(white, green, f.ink) * (0.68 + 0.64 * d.tone)
rain = warp(aniso_noise(scale=(40, 3), octaves=4, gain=0.6, seed=1599), amount=0.02, seed=1600)
stone = mix(stone, "#6f6654", stain * 0.75 * rain.smoothstep(0.5, 0.8))
stone = mix(stone, "#4a443a", 0.75 * (1 - f.edge))
material(relief=0.002, tile_size=3, base=surface(albedo=stone, roughness=0.36 + 0.2 * d.tone + 0.3 * (1 - f.edge), height=0.5 + 0.12 * d.height + 0.1 * own - 0.3 * (1 - f.edge)))
