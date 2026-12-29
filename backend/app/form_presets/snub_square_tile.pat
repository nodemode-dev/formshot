# Snub square tile floor, 1.4 m across: squares that tumble among triangles, honed cream and rose marble with slate, thin joints
polish = 0.5       # how much shine is left
veins  = 0.4       # how strongly the stone is veined
shades = ["#d8ccb6", "#b98f7c", "#4d5358", "#8d8674"]
pieces = [(0, 0, 0), (1, 0.9659, 0.9659), (2, -0.2041, 0.7618), (3, -0.7618, -0.2041), (2, 0.2041, -0.7618), (3, 0.7618, 0.2041)]
sides = [[(0.2588, -0.9659, 0.5, 1), (0.9659, 0.2588, 0.5, 1), (-0.2588, 0.9659, 0.5, 1), (-0.9659, -0.2588, 0.5, 1)], [(0.9659, -0.2588, -0.183, 1), (0.2588, 0.9659, -0.683, 1), (-0.9659, 0.2588, 1.183, 1), (-0.2588, -0.9659, 1.683, 1)], [(-0.2588, 0.9659, -0.5, 1), (-0.7071, -0.7071, 0.683, 1), (0.9659, -0.2588, 0.683, 1)], [(-0.9659, -0.2588, -0.5, 1), (0.7071, -0.7071, 0.683, 1), (0.2588, 0.9659, 0.683, 1)], [(0.2588, -0.9659, -0.5, 1), (0.7071, 0.7071, 0.683, 1), (-0.9659, 0.2588, 0.683, 1)], [(0.9659, 0.2588, -0.5, 1), (-0.7071, 0.7071, 0.683, 1), (-0.2588, -0.9659, 0.683, 1)]]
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
    return smoothstep(e, 0.018, 0.053), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=84).value
d    = fine_detail(id=t.id, size=0.04, specks=0.35, pits=0.2, cracks=0.15, seed=478)
vein = warp(fbm(freq=6, octaves=7, gain=0.6, mode="ridged", seed=592), amount=0.05, freq=6, octaves=4, seed=801).smoothstep(0.6, 0.95)
cloud = fbm(freq=13, octaves=6, gain=0.62, seed=571)
stone = t.kind_color * (0.62 + 0.76 * d.tone) * (1 + 0.35 * (r - 0.5) + 0.5 * (cloud - 0.5))
stone = mix(stone, mix("#e8e2d6", "#3a3530", r.threshold(0.75)), vein * veins * (0.3 + 0.7 * tile_random(t.id, seed=645).value))
joint = mix("#7d776b", "#a39c8e", d.tint)
material(relief=0.0025, tile_size=1.4, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.5 - 0.36 * polish + 0.12 * d.tone + 0.08 * cloud, t.height), height=0.8 * t.height + 0.08 * d.height + 0.07 * r))
