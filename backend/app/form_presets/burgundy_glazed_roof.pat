# Burgundy glazed roof, 2.4 m across: small flat tiles glazed gold, green, black and red and laid in great lozenges, hospice and cathedral roofs
moss = 0.2         # moss and dirt
wear = 0.3         # glaze worn off
@pixel(units=16, out="h1 id edge down")
def lay(x, y):
    best, me, ed, dn = -9, 0, 0, 0
    r = y * 1.5
    for k in range(3):
        j = floor(r) - k
        jj = (j + 24) % 24
        u = x - 0.5 * (jj % 2)
        i = floor(u)
        ii = (i + 16) % 16
        a = u - i - 0.5 + 0.02 * (rnd(ii, jj, 1) - 0.5)
        f = r - j + 0.04 * (rnd(ii, jj, 2) - 0.5) + 0.02 * (rnd(ii, jj, 3) - 0.5) * a * 4
        e = min(0.485 - abs(a), 1.9 - f)
        if e > 0:
            h = 0.42 * f + 0.06 * rnd(ii, jj, 5) + 0.05 * smoothstep(e, 0, 0.03)
            if h > best:
                best, me, ed, dn = h, 1 + ii + 16 * jj, smoothstep(e, 0.05, 0.0), f
    return max(best, 0), me, ed, dn
w    = lay()
@pixel(units=1, out="pick")
def lozenge(x, y, id):
    ii, jj = (id - 1) % 16, floor((id - 1) / 16)
    c = 2 * ii + jj % 2 + 1
    p = abs((c % 32) - 16) / 2
    q = abs((jj % 24) - 12) / 1.5
    s = p + q
    return 0 + (s < 11.5) + (s < 7.5) + (s < 3.5)
k    = lozenge(id=w.id)
own  = tile_random(w.id, seed=1461).value
d    = fine_detail(id=w.id, size=0.02, specks=0.35, pits=0.3, seed=1462)
soft = fbm(freq=6, octaves=9, gain=0.67, seed=1463)
glz  = ramp(k / 3, [(0, "#38332f"), (0.33, "#c09a4a"), (0.66, "#7e4232"), (1, "#4c6b4a")], interpolation="constant") * (0.6 + 0.4 * own + 0.4 * d.tone)
bare = peel_off(w.h1, id=w.id, amount=0.5 * wear, size=0.02, rough=0.7, curl=0, seed=1464).gone
wall = mix(glz, "#a8674a" * (0.5 + d.tone), bare)
grow = (soft - 0.78 + 0.4 * moss + 0.1 * w.edge).smoothstep(0, 0.06)
wall = mix(wall, "#59633a" * (0.4 + d.tone), grow)
material(relief=0.022, tile_size=2.4, base=surface(albedo=wall, roughness=mix(0.2 + 0.2 * own, 0.92, max(bare, grow)), height=w.h1 + 0.02 * d.height + 0.06 * grow))
