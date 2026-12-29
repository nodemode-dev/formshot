# Pointelle knit, 16 cm across: little hearts pricked in small holes on fine cotton rib, vintage baby vest in pale yellow
fluffy = 0.25       # loose fibres
holes = [[5.5, 1.5], [6.5, 1.5], [10.5, 1.5], [11.5, 1.5], [4.5, 2.85], [7.5, 2.85], [9.5, 2.85], [12.5, 2.85], [4.5, 4.2], [8.5, 4.2], [12.5, 4.2], [5.5, 5.55], [11.5, 5.55], [6.5, 6.9], [10.5, 6.9], [7.5, 8.25], [9.5, 8.25], [8.5, 9.6]]
opened = 0.12        # size of the holes
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=36, out="height id ply on lift")
def lace(x, y):
    q = y * 48 / 36
    lift = 0

    u, v, near = x, q, 9
    for cx, cy in holes:
        dx, dy = x - cx, q - cy
        dx, dy = dx - 18 * round(dx / 18), (dy - 24 * round(dy / 24)) * 36 / 48
        r = hypot(dx, dy) / (0.35 + opened)
        near = min(near, r)
        if r < 2.2:
            s = (sqrt(max(r * r - 1, 0)) / max(r, 0.001) - 1) * smoothstep(r, 2.2, 1.2)
            u, v = u + dx * s, v + dy * s * 48 / 36
    h, i, j, p = vee(u, v)
    on = smoothstep(near, 0.94, 1.1)
    rim = smoothstep(near, 1.7, 1.1)
    return on * (0.3 + 0.55 * h + 0.25 * rim), 1 + i % 36 + 36 * (j % 48), p * on, on, lift
k    = lace()
r    = tile_random(k.id, seed=277).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=791)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=337)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=635)
yarn = "#eadfae" * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.008, tile_size=0.16, base=surface(albedo=mix(mix("#3a332c", yarn, k.on), "#e0d8c8", hair * fluffy * 0.45 * k.on), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.7 * k.height + 0.2 * k.lift + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair, opacity=k.on))
