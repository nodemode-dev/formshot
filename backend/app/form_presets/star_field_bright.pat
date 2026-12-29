# Star field, 1000 m across: thousands of stars in every size and colour, the brightest with crossed rays, faint dust of far suns
@pixel(units=7, out="c hal ray tint")
def sun(x, y):
    c, hal, ray, tint = 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 7, gy % 7
            dx = x - gx - 0.5 - 0.8 * (rnd(a, b, 522) - 0.5)
            dy = y - gy - 0.5 - 0.8 * (rnd(a, b, 523) - 0.5)
            q, w = rnd(a, b, 524), rnd(a, b, 525)
            t = 0.0 + 6.283 * (rnd(a, b, 526) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 7
            if w > 0.4:
                s = 0.1 + 0.9 * q ** 5
                c = max(c, smoothstep(r, 0.05 * s + 0.012, 0.01 * s) if r < 0.2 else 0)
                hal = hal + 0.02 * s / (r * r * 14 + 0.02) * smoothstep(r, 0.5, 0.1) * s
                cr = smoothstep(min(abs(dx), abs(dy)), 0.011, 0) * smoothstep(max(abs(dx), abs(dy)), 0.52 * s, 0.02) ** 2
                ray = max(ray, cr * smoothstep(s, 0.22, 0.45))
                if r < 0.45:
                    tint = tint + (rnd(a, b, 521) - 0.5) * smoothstep(r, 0.45, 0.2)
    return c, hal, ray, tint
bright = 0.6       # brightness of the stars
s    = sun()
a    = scatter(count=5200, size=0.0018, scale=(0.4, 1), softness=1, outline="clean", rough=0, value=(0.05, 0.6), seed=531)
b    = scatter(count=700, size=0.0034, scale=(0.4, 1), softness=1, outline="clean", rough=0, value=(0.3, 1), seed=532)
den  = fbm(freq=3, octaves=7, gain=0.58, seed=533)
q, k = tile_random(b.id, seed=534).value, tile_random(a.id, seed=535).value
hue  = ramp((0.5 + s.tint).clamp(), ["#ff9a5a", "#ffe6c0", "#ffffff", "#8ab4ff"])
sm   = ramp(q, ["#ffb27a", "#ffffff", "#9ec2ff"]) * b.height.pow(2) + ramp(k, ["#ffd9b0", "#cfdcff"]) * (a.height * a.height * (0.4 + 1.4 * den.smoothstep(0.35, 0.65)))
haze = mix("#02030a", "#16203a", den.smoothstep(0.35, 0.75))
lum  = (s.c + 0.8 * s.ray + 0.45 * s.hal).clamp()
em   = sm * 1.4 + hue * lum * 2 + haze
material(relief=0.004, tile_size=1000, base=surface(albedo=mix(mix("#202126", "#2a2f3c", den), "#dfe2ea", max(lum, b.height)), roughness=0.72 + 0.35 * den, height=0.5 * lum + 0.2 * b.height + 0.25 * den, emissive=em * (0.4 + 1.6 * bright)))
