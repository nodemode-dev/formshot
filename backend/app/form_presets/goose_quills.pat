# Goose flight feathers, 40 cm across: a wing of long grey-brown quills side by side, pale shafts and pale rims, split barbs
splits = 0.5       # open splits in the vanes
@pixel(units=6, out="height id shaft rim barb")
def quills(x, y):
    best, me, sh, rm, bb = 0, 0, 0, 0, 0
    for g in range(4):
        i = floor(x) + g - 2
        u = i % 6
        for k in range(2):
            t = y / 6 - 0.17 * u - k + 1
            t = t - floor(t) + k
            c = x - i - 0.55 - 0.55 * (t - 0.6) ** 2
            w = 0.95 * smoothstep(t, 0, 0.12) * sqrt(max(1 - (t / 1.45) ** 5, 0))
            left, right = 0.35 * w, w
            e = min(c + left, right - c)
            f = t * 6 - 0.8 * abs(c)
            n = noise(f, abs(c), 0.5, 1.2, 1141 + u + 9 * (c > 0))
            e -= 0.16 * splits * smoothstep(n, 0.55, 0.7) * smoothstep(abs(c), 0.05, 0.4)
            if e > 0 and t < 1.45:
                z = 0.12 + 0.32 * t + 0.25 * (0.55 - c * 0.45) + 0.1 * smoothstep(e, 0, 0.08)
                if z > best:
                    best, me, sh, rm = z, 1 + u, smoothstep(abs(c), 0.045 * (1.3 - 0.6 * t), 0.015), smoothstep(e, 0.09, 0.02)
                    bb = 0.5 + 0.5 * sin(34 * f + 2 * noise(x, y, 0.3, 0.3, 1142))
    return best, me, sh, rm, bb
q    = quills()
r    = tile_random(q.id, seed=1151).value
fine = fbm(freq=90, octaves=4, gain=0.85, seed=1152)
vane = mix("#5a4d43", "#8d7e70", 0.4 * q.barb + 0.3 * r + 0.3 * fine)
col  = mix(mix(vane, "#d8cdba", q.rim * 0.75), "#efe6d2", q.shaft)
material(relief=0.045, tile_size=0.4, base=surface(albedo=col, roughness=0.6 - 0.12 * q.barb - 0.15 * q.shaft, height=q.height + 0.018 * q.barb + 0.07 * q.shaft))
