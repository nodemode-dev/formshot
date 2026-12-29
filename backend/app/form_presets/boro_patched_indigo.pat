# Boro patchwork, 70 cm across: many times mended indigo cotton, faded patches over patches held by rows of white running stitches
worn = 0.5         # fading and rubbing
parts = [(20, 16, 22, 15), (66, 12, 20, 17), (92, 34, 17, 16), (44, 40, 19, 14), (10, 52, 17, 19), (72, 58, 18, 13), (36, 74, 23, 14), (84, 84, 21, 15), (58, 92, 12, 11), (6, 90, 11, 12)]
@pixel(units=100, out="id edge st run")
def lay(x, y):
    me, e, tx = 0, 9, y
    for k, (cx, cy, hw, hh) in enumerate(parts):
        px, py = x - cx, y - cy
        px, py = px - 100 * round(px / 100), py - 100 * round(py / 100)
        d = min(hw - abs(px) + 0.05 * py, hh - abs(py) + 0.04 * px) + 0.5 * noise(x, y, 5, 5, 700 + k) + 0.25 * noise(x, y, 1, 1, 720 + k)
        if d > 0:
            me, e = k + 1, d
    u, v = x, y + 0.5 * noise(x, y, 14, 9, 731)
    if me % 3 == 1:
        u, v = y, x + 0.5 * noise(x, y, 9, 14, 732)
    j = floor(v / 2)
    b = v / 2 - j - 0.5
    f = (u + 1.3 * rnd(j % 50, me, 733)) / 2
    a = f - floor(f) - 0.5
    st = smoothstep(abs(a), 0.3, 0.22) * sqrt(max(1 - (b / 0.17) ** 2, 0)) * (rnd(floor(f) % 50, j % 50, 734) > 0.04)
    return me, e, st, 0.5 + 0.5 * sin(6.2832 * (f * 3 + b * 2))
p    = lay()
q, q2 = tile_random(p.id, seed=741).value, tile_random(p.id, seed=742).value
gx, gy = aniso_noise(scale=(240, 40), octaves=3, gain=0.8, seed=743), aniso_noise(scale=(40, 240), octaves=3, gain=0.8, seed=744)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=745)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=746)
base_ = ramp(q, [(0, "#1c2947"), (0.3, "#2c4470"), (0.55, "#4c6b94"), (0.75, "#7b93a8"), (0.9, "#a8a28c"), (1, "#3f3a3c")], interpolation="constant")
lines_ = waves(shape="square", freq=(50, 0), softness=0.2)
base_ = mix(base_, base_ * 0.4 + "#cfd2cc" * 0.5, lines_ * q2.threshold(0.72))
base_ = mix(base_, "#b9bcb4", ((soft - 0.42) * 2.2 * worn + 0.3 * (1 - p.edge.smoothstep(0, 1.2)) * worn).clamp())
dip  = p.st.blur(0.005)
body = base_ * (0.62 + 0.32 * gx + 0.32 * gy + 0.12 * fine) * (0.55 + 0.45 * p.edge.smoothstep(0, 0.5)) * (1 - 0.3 * dip * (1 - p.st))
body = mix(body, mix("#c9c4b4", "#ece8da", p.run), p.st.smoothstep(0.1, 0.5))
material(relief=0.009, tile_size=0.7, base=surface(albedo=body, roughness=0.88, height=0.25 + 0.3 * p.edge.smoothstep(0, 0.6) + 0.1 * q + 0.1 * (gx + gy) + 0.12 * soft - 0.25 * dip + 0.3 * p.st))
