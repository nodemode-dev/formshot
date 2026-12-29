# Partridge flank, 20 cm across: grey-cream feathers crossed by chestnut and black bars, buff shafts
bars = 0.9         # strength of the bars
@pixel(units=7, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(4):
        j = floor(y / 0.875) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 7, j % 8
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.18 * (rnd(u, v, 981) - 0.5)
            t = (y / 0.875 - j - 0.18 * rnd(u, v, 982)) / 2.2
            dx -= 0.0 * (rnd(u, v, 983) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.675 * (1 - t ** 3.4) ** 0.5 * smoothstep(t, -0.2, 0.5)
                e = w - abs(dx) - 0.03 * (0.5 + 0.5 * noise(dx, (t * 1.925 - 0.6 * abs(dx)), 0.05, 0.3, 986 + u + 7 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 984)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 7 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(34 * (t * 1.925 - 0.6 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 985 + u + 7 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=991).value
verm = (aniso_noise(scale=(60, 150), octaves=3, gain=0.8, seed=992) * 1.5 - 0.25).clamp()
bow  = p.t - 0.13 * p.a * p.a
rust = (0.05 - abs(bow - 0.76)).smoothstep(0, 0.012)
ink  = (0.024 - abs(bow - 0.685)).smoothstep(0, 0.01)
pale = (0.022 - abs(bow - 0.645)).smoothstep(0, 0.01)
base = mix("#79736a", "#c2b8a6", 0.5 * verm + 0.25 * r + 0.25 * p.barb)
col  = mix(mix(mix(base, "#efe5cf", pale), "#2b2625", ink), "#8c4322", rust * bars)
shaft = (0.06 - abs(p.a)).smoothstep(0, 0.03)
col  = mix(col, "#dcc59a", shaft * 0.7) * (0.78 + 0.25 * p.barb)
material(relief=0.03, tile_size=0.2, base=surface(albedo=col, roughness=0.78, height=p.height + 0.03 * p.barb + 0.03 * shaft))
