# Amygdaloidal basalt, 30 cm across: dark lava whose bubbles filled with almonds of white zeolite, green rims and a few clear hollows

almonds = 0.7      # how many bubbles are filled
@pixel(units=7, out="z id dome")
def nut(x, y):
    best, who, dm = 9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            me = 1 + u + 7 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 624) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 625) - 0.5)
            a = 0.4 + 0.9 * (rnd(u, v, 621) - 0.5)
            qx, qy = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
            r0 = 0.08 + 0.32 * rnd(u, v, 622) ** 2
            z = hypot(qx / 1.6, qy * (1 + 0.5 * qx)) / r0 + 0.16 * fbm(x, y, 0.4, 0.4, 623, 3)
            if z < best:
                best, who, dm = z, me, sqrt(max(1 - z * z, 0))
    return best, who, dm
n = nut()
own, two = tile_random(n.id, seed=628).value, tile_random(n.id, seed=629).value
in_ = (1 - n.z).smoothstep(0, 0.05)
full = in_ * (almonds - own).smoothstep(0, 0.01)
bare = in_ * (own - almonds).smoothstep(0, 0.01)
rim = full * (n.z - 0.74).smoothstep(0, 0.06)
star = fbm(freq=44, octaves=4, gain=0.7, seed=630)
d = fine_detail(size=0.02, specks=0.5, pits=0.3, seed=631)
lava = palette(colors=[(0, "#3f3d3f"), (0.5, "#4e4a49"), (0.85, "#55433f")], size=0.15, seed=632)
fill = ramp(two, [(0, "#e8e2d6"), (0.5, "#dcc3b2"), (0.72, "#c7d2c4"), (0.88, "#eee9df")], interpolation="constant") * (0.7 + 0.6 * star)
stone = mix(mix(lava, fill, full), "#5d7f63", 0.85 * rim)
stone = mix(stone, "#28282a", 0.7 * bare) * (0.58 + 0.84 * d.tone)
material(relief=0.02, tile_size=0.3, base=surface(albedo=stone, roughness=mix(0.84, 0.3, full) + 0.1 * d.tone, height=0.5 + 0.12 * d.height + 0.12 * full * n.dome - 0.5 * bare * n.dome))
