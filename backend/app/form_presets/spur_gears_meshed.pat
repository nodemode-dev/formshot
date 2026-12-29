# Meshing spur gears, 24 cm across: steel gears in a square train, teeth locked into each other, lightening holes, keyed shafts, a film of oil
oil = 0.4          # oil between the teeth
@pixel(units=4, out="height id kind r")
def form(x, y):
    best, me, k, rr = 0.05, 0, 0, 0
    for n in range(3):
        for m in range(3):
            i, j = floor(x) + n - 1, floor(y) + m - 1
            c = (i + 4) % 4 + 4 * ((j + 4) % 4)
            p = (abs(i) + abs(j)) % 2
            dx, dy = x - i - 0.5, y - j - 0.5
            r, t = hypot(dx, dy), atan2(dy, dx) / 6.2832
            f = abs(fract(t * 20 + 0.5 * p) - 0.5) * 2
            e = 0.5 + 0.052 * clamp((f - 0.5) * 3.2 + 6 * (0.5 - r) * 0.6, -1, 1) - r
            if e > 0:
                z = 0.62 + 0.16 * smoothstep(e, 0, 0.014)
                z -= 0.2 * smoothstep(r, 0.375, 0.36) * smoothstep(r, 0.155, 0.17)
                q = abs(fract(t * 6 + 0.25) - 0.5) * 6.2832 * r / 6
                h = hypot(q, r - 0.268)
                kd = 1
                if h < 0.072:
                    z, kd = 0.1, 0
                if r < 0.1:
                    z, kd = 0.9 - 0.06 * smoothstep(r, 0.08, 0.1) , 2
                    if r > 0.092:
                        z = 0.6
                    if abs(dx) < 0.022 and dy > 0.06:
                        z = 0.8
                if z > best:
                    best, me, k, rr = z, 1 + c, kd, r
    return best, me, k, rr
m    = form()
r    = tile_random(m.id, seed=320).value
turn = 0.5 + 0.5 * sin(m.r * 300)
fine = fbm(freq=100, octaves=3, gain=0.9, seed=327)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=334)
on   = m.height.threshold(0.3)
low  = 1 - cavity(m.height, radius=0.012, strength=7)
film = (low * 0.8 + soft - 0.72 + 0.4 * oil).smoothstep(0, 0.35) + 0 * m.kind
material(relief=0.07, tile_size=0.24, base=surface(albedo=mix(mix("#2c2a27", "#46423c", fine), mix(mix("#a3a7aa", "#dddfe0", 0.35 * turn + 0.4 * r + 0.25 * fine), "#857a69", film * 0.65), on), metallic=on, roughness=mix(0.4, 0.18 + 0.12 * turn + 0.1 * film + 0.05 * fine, on), height=m.height))
