# Gold-sprinkled lacquer, 30 cm across: black lacquer with chrysanthemums and grasses in sprinkled gold powder, thin raised lines, dust fading off
dust = 0.5         # gold dust in the ground
@pixel(units=3, out="line fill haze")
def form(x, y):
    ln, fl, hz = 0, 0, 0
    for k in range(5):
        cx, cy, R = 3 * rnd(k, 1, 761), 3 * rnd(k, 2, 768), 0.26 + 0.2 * rnd(k, 3, 775)
        dx, dy = x - cx, y - cy
        dx, dy = dx - 3 * round(dx / 3), dy - 3 * round(dy / 3)
        r, t = hypot(dx, dy), atan2(dy, dx) / 6.2832 + rnd(k, 4, 782)
        n = 16
        if r < R * 1.08:
            ln, fl = 0, 0
            for l in range(2):
                f = (fract(t * n + 0.5 * l) - 0.5) * 2
                Rl = R * (1 - 0.34 * l)
                e = Rl * (0.9 + 0.1 * sqrt(1 - f * f)) - r
                if e > 0:
                    ln = max(smoothstep(e, 0.012, 0.005), smoothstep(abs(f), 0.8, 0.95) * (r > 0.16 * R))
                    fl = 0.35 + 0.5 * smoothstep(r, 0, Rl) * (1 - 0.6 * l) + 0.2 * l
            if r < R * 0.17:
                ln, fl = 1, 1
        hz = max(hz, smoothstep(r, R * 2.4, R * 0.9))
    for k in range(9):
        bx = 3 * rnd(k, 6, 789)
        dy = y - 3 * rnd(k, 7, 796)
        dy = dy - 3 * round(dy / 3)
        s = dy + 0.9
        bend = (rnd(k, 8, 803) - 0.5) * 1.1
        dx = x - bx - bend * (1.8 - s) ** 2 * 0.35
        dx = dx - 3 * round(dx / 3)
        if s > 0 and s < 1.8 and fl < 0.1:
            ln = max(ln, smoothstep(abs(dx), 0.011 * (0.3 + s / 1.8) + 0.004, 0.002 + 0.006 * s / 1.8))
    return ln, fl, hz
m    = form()
g    = white_noise(cells=620, seed=810)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=817)
pow_ = max(m.line, ((m.fill * 0.85 - g * 0.9).smoothstep(0, 0.1)))
mist = (m.haze * soft * dust * 0.75 - g * 0.8 + 0.12 * dust).smoothstep(0, 0.05)
on   = max(pow_, mist).threshold(0.5)
fine = fbm(freq=100, octaves=3, gain=0.9, seed=824)
material(relief=0.0025, tile_size=0.3, base=surface(albedo=mix(mix("#201e1f", "#2b2828", soft), mix("#d6a245", "#f3d384", fine), on), metallic=on, roughness=mix(0.05 + 0.03 * soft, 0.28 + 0.1 * fine, on), height=0.5 + 0.3 * m.line + 0.14 * m.fill + 0.02 * on))
