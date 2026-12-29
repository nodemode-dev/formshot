# Shimmer disc wall, 50 cm across: small mirror discs hung on pins over dark backing, each swung its own way by the wind
wind = 0.6         # how far the discs swing
@pixel(units=8, out="height id on pin")
def form(x, y):
    best, me, o, p = 0, 0, 0, 0
    for k in range(2):
        for n in range(2):
            i, j = floor(x + 0.5) + n - 1, floor(y) + k - 1
            c = (i + 8) % 8 + 8 * ((j + 8) % 8)
            dx, dy = x - i - 0.5, y - j - 0.62
            dx, dy = x - (i + 0.5), y - (j + 0.55)
            r = hypot(dx, dy)
            if r < 0.485:
                gx, gy = (rnd(c, 1, 856) - 0.5) * wind * 0.9, (rnd(c, 2, 863) - 0.3) * wind * 0.9
                z = 0.55 + gx * dx + gy * (dy + 0.4)
                if z > best:
                    best, me, o = z, 1 + c, smoothstep(r, 0.485, 0.475)
                q = hypot(dx, dy + 0.38)
                if q < 0.045:
                    p = 1
                    best = best + 0.14
    return best, me, o, p
m    = form()
r    = tile_random(m.id, seed=870).value
fine = fbm(freq=90, octaves=3, gain=0.85, seed=877)
on   = m.on.threshold(0.5)
back = mix("#26282b", "#3a3d41", fine)
face = ramp(r, [(0, "#c9ccce"), (0.45, "#e9eaea"), (0.7, "#d6c6a2"), (0.85, "#c2cfd8"), (1, "#eeeeec")])
material(relief=0.09, tile_size=0.5, base=surface(albedo=mix(back, mix(face, "#8d8f91", m.pin), on), metallic=on, roughness=mix(0.6, 0.07 + 0.08 * fine, on), height=m.height * on))
