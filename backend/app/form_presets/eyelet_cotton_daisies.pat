# Eyelet cotton, 16 cm across: small punched holes set in rings like daisies on fine white lawn, each hole bound with stitches
puff = 0.5         # how far the stitching stands up
@pixel(units=6, out="d rim ray sat")
def cut(x, y):
    d, rim, ray, sat = 9, 0, 0, 0
    for k in range(2):
        px, py = x - 1.5 * k, y - 1.5 * k
        px, py = px - 3 * round(px / 3), py - 3 * round(py / 3)
        r, a = hypot(px, py), atan2(py, px)
        n = round(a / 0.7854) * 0.7854
        qx, qy = px - 0.62 * cos(n), py - 0.62 * sin(n)
        e, f = hypot(qx, qy), atan2(qy, qx)
        if r < 0.3:
            e, f = r, a
        h_ = 0.13 + 0.05 * (r < 0.3)
        if e - h_ < d:
            d = e - h_
            rim = sqrt(max(1 - ((d - 0.05) / 0.055) ** 2, 0))
            ray = sin(f * 20)
    return d, rim, ray, sat
c    = cut()
gx, gy = aniso_noise(scale=(300, 50), octaves=3, gain=0.8, seed=325), aniso_noise(scale=(50, 300), octaves=3, gain=0.8, seed=601)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=86)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=463)
on   = c.d.smoothstep(0, 0.012)
st   = max(c.rim, c.sat)
thr  = 0.5 + 0.5 * c.ray
pull = st.blur(0.02)
cloth = mix("#cfcbc0", "#efede6", (0.35 * gx + 0.35 * gy + 0.3 * soft).clamp()) * (0.93 + 0.12 * fuzz)
body = mix(cloth * (1 - 0.14 * pull), mix("#cfcbc0", "#efede6", 0.45 + 0.55 * thr) * 1.02, st.smoothstep(0.1, 0.5))

material(relief=0.004, tile_size=0.16, base=surface(albedo=mix("#4a4642", body, on), roughness=0.86 - 0.2 * st, height=on * (0.42 + 0.06 * (gx + gy) + 0.12 * soft + st * (0.2 + 0.55 * puff) * (0.75 + 0.25 * thr)), opacity=on))
