# Feather and fan lace, 20 cm across: old shale shawl, scalloped waves with fans of small holes, airy sea green wool
fluffy = 0.25       # loose fibres
holes = [[4.6, 3], [6.8, 3], [9, 3], [11.2, 3], [13.4, 3]]
opened = 0.3        # size of the holes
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
    q = y * 36 / 36
    lift = 0
    q = q + 1.9 * cos(6.2832 * (x - 9) / 18) + 0.0
    lift = 0.5 + 0.5 * cos(6.2832 * (x - 9) / 18)
    u, v, near = x, q, 9
    for cx, cy in holes:
        dx, dy = x - cx, q - cy
        dx, dy = dx - 18 * round(dx / 18), (dy - 6 * round(dy / 6)) * 36 / 36
        r = hypot(dx, dy) / (0.35 + opened)
        near = min(near, r)
        if r < 2.2:
            s = (sqrt(max(r * r - 1, 0)) / max(r, 0.001) - 1) * smoothstep(r, 2.2, 1.2)
            u, v = u + dx * s, v + dy * s * 36 / 36
    h, i, j, p = vee(u, v)
    on = smoothstep(near, 0.94, 1.1)
    rim = smoothstep(near, 1.7, 1.1)
    return on * (0.3 + 0.55 * h + 0.25 * rim), 1 + i % 36 + 36 * (j % 36), p * on, on, lift
k    = lace()
r    = tile_random(k.id, seed=407).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=37)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=843)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=225)
yarn = "#8fb5a6" * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.016, tile_size=0.2, base=surface(albedo=mix(mix("#3a332c", yarn, k.on), "#e0d8c8", hair * fluffy * 0.45 * k.on), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.7 * k.height + 0.2 * k.lift + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair, opacity=k.on))
