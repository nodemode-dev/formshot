# Hawksbill turtle shell, 50 cm across: overlapping amber plates with dark rays bursting from one corner, glassy polish, toothed rims
dark = 0.5         # share of dark rays
@pixel(units=3, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(3):
        j = floor(y / 0.75) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 3, j % 4
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.1 * (rnd(u, v, 1371) - 0.5)
            t = (y / 0.75 - j - 0.1 * rnd(u, v, 1372)) / 1.75
            dx -= 0.0 * (rnd(u, v, 1373) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.775 * (1 - t ** 3.2) ** 0.5 * smoothstep(t, -0.2, 0.5)
                e = w - abs(dx) - 0.05 * (0.5 + 0.5 * noise(dx, (t * 1.312 - 0.5 * abs(dx)), 0.05, 0.3, 1376 + u + 3 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 1374)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 3 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(26 * (t * 1.312 - 0.5 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 1375 + u + 3 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=1381).value
@pixel(units=1, out="ray fleck")
def burst(x, y, a=p.a, t=p.t, m=p.id):
    th, d = atan2(a * 0.75, t + 0.08), hypot(a * 0.75, t + 0.08)
    k = 1383 + (m * 7) % 50
    return noise(th + 0.09 * fbm(a, t, 0.2, 0.2, k + 60, 3), d * 0.3, 0.115, 0.42, k) + 0.6 * noise(th, d, 0.045, 0.45, k + 1), fbm(a, t, 0.14, 0.3, k + 2, 4)
b    = burst()
amb  = ramp(0.5 * r + 0.5 * p.t, [(0, "#c9721e"), (0.5, "#e8a540"), (1, "#f0cc7c")])
deep = (b.ray + 0.45 * b.fleck - 0.42 + 0.85 * dark - 0.35 * p.t).smoothstep(-0.05, 0.22)
fine = fbm(freq=70, octaves=5, gain=0.75, seed=1385)
col  = mix(mix(amb, "#8a3d14", (deep * 1.8).clamp()), "#33201a", (deep * 1.6 - 0.5).clamp())
col  = mix(col, "#e0bd80", (0.03 - p.e).smoothstep(0, 0.03) * 0.5) * (0.9 + 0.16 * fine)
material(relief=0.05, tile_size=0.5, base=surface(albedo=col, roughness=0.12 + 0.14 * fine, height=p.height + 0.012 * fine))
