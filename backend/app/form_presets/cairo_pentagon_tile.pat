# Cairo pentagon paving tile, 2 m across: five-sided concrete tiles in fours that make crossing long hexagons, sand, buff and grey
worn = 0.3         # how far feet have paled it
vary = 0.35         # how much one piece differs from the next
shades = ["#b5a68a", "#9b8f7b", "#c8b897"]
pieces = [(0, 0.3613, 0.6047), (1, -0.6047, 0.3613), (2, -0.3613, -0.6047), (0, 0.6047, -0.3613)]
sides = [[(-0.2588, 0.9659, 0, 1), (-0.9659, 0.2588, 0.683, 1), (-0.2588, -0.9659, 1.183, 1), (0.7071, -0.7071, 0.683, 1), (0.9659, 0.2588, 0, 1)], [(0.7071, 0.7071, 0.683, 1), (-0.2588, 0.9659, 0, 1), (-0.9659, -0.2588, 0, 1), (-0.2588, -0.9659, 0.683, 1), (0.9659, -0.2588, 1.183, 1)], [(0.2588, 0.9659, 1.183, 1), (-0.7071, 0.7071, 0.683, 1), (-0.9659, -0.2588, 0, 1), (0.2588, -0.9659, 0, 1), (0.9659, -0.2588, 0.683, 1)], [(0.2588, 0.9659, 0.683, 1), (-0.9659, 0.2588, 1.183, 1), (-0.7071, -0.7071, 0.683, 1), (0.2588, -0.9659, 0, 1), (0.9659, 0.2588, 0, 1)]]
@pixel(units=3, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x * 1.9319, y * 1.931852
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    wx, wy = 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        qx = x - 1.9319 * round((x - ox) / 1.9319)
        qy = y - 1.9319 * round((y - oy) / 1.9319)
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * qx + ny * qy + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, wx, wy = inside, real, c, ox + x - qx, oy + y - qy
    me = 1 + (round(wx * 20) + 464) % 116 + 116 * ((round(wy * 20) + 464) % 116)
    return smoothstep(e, 0.012, 0.062), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=146).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=856)
walk = fbm(freq=4, octaves=8, gain=0.66, seed=70).smoothstep(0.38, 0.68)
body = t.kind_color * (0.6 + 0.8 * d.tone) * (1 + vary * (r - 0.5))
body = mix(body, "#b9b0a1", walk * worn * (0.35 + 0.6 * d.tone))
joint = mix("#59534b", "#7c766b", d.tint)
material(relief=0.005, tile_size=2, base=surface(albedo=mix(joint, body, t.height),
    roughness=mix(0.94, 0.7 - 0.2 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.04 * walk))
