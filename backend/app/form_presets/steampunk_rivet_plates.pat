# Steampunk plates, 1.2 m across: patchwork of brass, copper and blackened steel sheets lapped over each other with rows of domed rivets, oil and verdigris
age  = 0.5         # tarnish and verdigris
@pixel(units=8, out="height id riv e")
def lap(x, y):
    best, me, rv, ee = 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x / 2) + m - 1, floor(y / 2) + n - 1
            a, b = i % 4, j % 4
            w, z = 1.05 + 0.55 * rnd(a, b, 1071), 1.05 + 0.55 * rnd(a, b, 1072)
            px, py = x - 2 * i - 1 - 0.5 * (rnd(a, b, 1073) - 0.5), y - 2 * j - 1 - 0.5 * (rnd(a, b, 1074) - 0.5)
            e = min(min(w - abs(px), z - abs(py)), (w + z - 0.35 - abs(px) - abs(py)) * 0.7071)
            if e > 0:
                hh = 0.2 + 0.45 * rnd(a, b, 1075) + 0.05 * smoothstep(e, 0, 0.04)
                if hh > best:
                    k = floor(rnd(a, b, 1076) * 3) * 0.05 + 0.25
                    s = px
                    if w - abs(px) < z - abs(py):
                        s = py
                    f = s / k
                    dd = hypot((f - floor(f) - 0.5) * k, e - 0.14)
                    on = (abs(px) < w - 0.14 or w - abs(px) < z - abs(py)) * (max(abs(px) / w, abs(py) / z) > 0.5) * (abs(s) < min(w, z) - 0.3)
                    best, me, rv, ee = hh, 1 + a + 4 * b, sqrt(max(1 - (dd / 0.062) ** 2, 0)) * on, e
    return best, me, rv, ee
s    = lap()
r    = tile_random(s.id, seed=1077).value
br   = warp(aniso_noise(scale=(120, 6), octaves=4, gain=0.7, seed=1078), amount=0.01, freq=5, seed=1079)
soft = fbm(freq=5, octaves=7, gain=0.62, seed=1080)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1081)
met  = ramp(r, [(0, "#d2a656"), (0.3, "#cf8a62"), (0.55, "#9b9da0"), (0.75, "#b88d48"), (0.9, "#dcae92")], interpolation="constant") * (0.85 + 0.22 * br)
tar  = (soft + 0.25 * (fine - 0.5) - 0.72 + 0.32 * age + 0.2 * (0.12 - s.e).smoothstep(0, 0.12)).smoothstep(0, 0.04).threshold(0.5)
tar  = tar * (1 - s.riv.smoothstep(0.5, 0.7).threshold(0.5))
crust = mix(mix("#4f4438", "#6a5a42", fine), "#5f9684", (fine - 0.5 + 0.8 * (soft - 0.55)).smoothstep(0, 0.1))
material(relief=0.02, tile_size=1.2, base=surface(albedo=mix(met, crust, tar), roughness=mix(0.26 + 0.2 * br, 0.8, tar), height=s.height + 0.14 * s.riv + 0.02 * br + 0.015 * tar, metallic=1 - tar))
