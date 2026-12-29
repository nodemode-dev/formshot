# Ice-wedge polygons, 90 m across: tundra from the air, sunken wet polygons with raised double rims, dark troughs and small ponds
@pixel(units=6, out="edge id u v")
def net(x, y):
    X = x + 0.16 * fbm(x, y, 0.6, 0.6, 188, 4)
    Y = y + 0.16 * fbm(x, y, 0.6, 0.6, 189, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 6, gy % 6
            dx = X - gx - 0.5 - 0.8 * (rnd(a, b, 181) - 0.5)
            dy = Y - gy - 0.5 - 0.8 * (rnd(a, b, 182) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 183)
                f2, f1, me = f1, d, 1 + a + b * 6
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
thaw = 0.5         # how many polygons hold water
g    = net()
r    = tile_random(g.id, seed=182).value
soft = fbm(freq=6, octaves=8, gain=0.66, seed=183)
tro  = (0.09 - g.edge).smoothstep(0, 0.07)
rim  = (0.13 - abs(g.edge - 0.22)).smoothstep(0, 0.12)
bowl = g.edge.smoothstep(0.28, 0.6)
pond = (bowl * (thaw + 0.35 - r + 0.5 * (soft - 0.5))).smoothstep(0.12, 0.2)
wetc = tro * fbm(freq=9, octaves=5, gain=0.6, seed=184).smoothstep(0.48, 0.56)
turf = palette(colors=[(0, "#76694a"), (0.35, "#8a7c58"), (0.6, "#626344"), (0.85, "#a18c62"), (1, "#7c5c42")], size=0.06, speckle=0.5, seed=185)
d    = fine_detail(size=0.012, specks=0.5, pits=0.3, seed=186)
turf = mix(turf, "#b0a06c", rim * 0.6) * (0.55 + 0.9 * d.tone)
turf = mix(turf, "#4a4a30", max(tro * 0.7, bowl * 0.45))
wat  = max(pond, wetc)
h    = 0.4 + 0.4 * rim - 0.45 * tro - 0.15 * bowl + 0.12 * soft + 0.05 * d.height
material(relief=0.02, tile_size=90, base=surface(albedo=mix(turf, mix("#25333a", "#3d5560", soft), wat), roughness=mix(0.94, 0.06, wat), height=mix(h, 0.16, wat)))
