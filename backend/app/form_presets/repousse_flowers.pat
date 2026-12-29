# Repousse flowers, 30 cm across: silver sheet beaten up from behind into full blossoms and curling leaves, the ground matted with a ring punch
polish = 0.5       # bright rubbing on the high places
bed  = worley(scale=42, jitter=0.6, seed=418)
@pixel(units=3, out="height petal")
def form(x, y):
    best, pt = 0, 0
    for k in range(3):
        for n in range(3):
            i, j = floor(x) + n - 1, floor(y) + k - 1
            c = (i + 3) % 3 + 3 * ((j + 3) % 3)
            cx, cy = i + 0.5 + 0.2 * (rnd(c, 1, 425) - 0.5), j + 0.5 + 0.2 * (rnd(c, 2, 432) - 0.5)
            dx, dy = x - cx, y - cy
            r, a = hypot(dx, dy), atan2(dy, dx) / 6.2832 + rnd(c, 3, 439)
            np = 5 + floor(rnd(c, 4, 446) * 3)
            R = 0.4 + 0.08 * rnd(c, 5, 453)
            for l in range(3):
                Rl = R * (1 - 0.27 * l)
                t = a * np + 0.5 * l
                f = (t - floor(t) - 0.5) * 2
                edge = Rl * (0.72 + 0.28 * sqrt(max(1 - f * f, 0))) * (1 - 0.06 * smoothstep(abs(f), 0.12, 0)) - r
                if edge > 0 and r < Rl:
                    z = 0.2 + 0.22 * l + 0.34 * smoothstep(edge, 0, 0.1) * (0.6 + 0.4 * sqrt(max(1 - f * f, 0))) + 0.05 * sin(f * 9) * smoothstep(edge, 0.15, 0.03)
                    if z > best:
                        best, pt = z, 1
            if r < 0.075:
                best = max(best, 0.75 + 0.25 * sqrt(1 - (r / 0.075) ** 2))
            for l in range(2):
                b = 6.2832 * (l * 0.5 + 0.125 + 0.1 * rnd(c, 6 + l, 460))
                u, v = (dx - 0.56 * cos(b)) * cos(b) + (dy - 0.56 * sin(b)) * sin(b), (dy - 0.56 * sin(b)) * cos(b) - (dx - 0.56 * cos(b)) * sin(b)
                v = v + 0.5 * u * u
                w = 0.1 * (1 - (u / 0.24) ** 2)
                if abs(u) < 0.24 and abs(v) < w:
                    z = 0.1 + 0.3 * smoothstep(w - abs(v), 0, 0.05) - 0.12 * smoothstep(abs(v), 0.014, 0) + 0.04 * sin((u - abs(v)) * 90)
                    if z > best:
                        best, pt = z, 1
    return best, pt
m    = form()
h    = m.height.blur(0.0025)
ringp = (0.09 - abs(bed.f1 - 0.3)).smoothstep(0, 0.09) * (1 - m.petal)
beat = worley(scale=30, bend=0.2, seed=467).f1
soft = fbm(freq=6, octaves=8, gain=0.67, seed=474)
low  = 1 - cavity(h, radius=0.012, strength=8)
dark = (low + soft - 0.5 + 0.3 * (1 - m.petal)).smoothstep(0, 0.6)
bright = h.smoothstep(0.35, 0.8) * polish
material(relief=0.06, tile_size=0.3, base=surface(albedo=mix(mix(mix("#b8b5ae", "#d8d6d0", soft), "#827d77", dark * 0.8), "#f0eee8", bright), metallic=1, roughness=0.3 + 0.2 * dark - 0.16 * bright + 0.05 * beat, height=h + 0.05 * ringp + 0.02 * beat))
