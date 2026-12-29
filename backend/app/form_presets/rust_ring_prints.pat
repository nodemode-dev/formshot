# Rust rings from cans, 60 cm across: an enamelled steel shelf printed with brown rings where wet tins stood, some whole, some half, some smeared
rings = 0.6        # strength of the prints
@pixel(units=4, out="ring_ film id")
def form(x, y):
    a, f, me = 0, 0, 0
    for k in range(5):
        for n in range(5):
            i, j = floor(x) + n - 2, floor(y) + k - 2
            c = (i + 4) % 4 + 4 * ((j + 4) % 4)
            for q in range(2):
                w = c + 16 * q
                dx, dy = x - i - 0.5 - 1.1 * (rnd(w, 1, 157) - 0.5), y - j - 0.5 - 1.1 * (rnd(w, 2, 164) - 0.5)
                r, t = hypot(dx, dy), atan2(dy, dx)
                R = 0.34 + 0.13 * floor(rnd(w, 3, 171) * 3)
                s = 0.45 + 0.55 * rnd(w, 4, 178)
                arc = smoothstep(cos(t - 6.2832 * rnd(w, 5, 185)), -1.1 + 1.5 * rnd(w, 6, 192), 0.3 + 0.6 * rnd(w, 6, 199))
                wd = 0.018 + 0.02 * rnd(w, 7, 206) + 0.012 * noise(x, y, 0.3, 0.3, 213)
                z = smoothstep(abs(r - R + 0.01 * noise(x, y, 0.6, 0.6, 220)), wd, wd * 0.3) * arc * s
                a = max(a, z)
                f = max(f, 0.3 * s * arc * smoothstep(r, R, R - 0.1) * smoothstep(r, R - 0.35, R - 0.05))
    return a, f, me
m    = form()
soft = fbm(freq=6, octaves=8, gain=0.68, seed=227)
gr   = fbm(freq=70, octaves=5, gain=0.8, seed=234)
print_ = (m.ring_ * (0.5 + rings) * (0.45 + 1.1 * gr)).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=241)
nick = scatter(count=26, size=0.012, scale=(0.15, 1), profile="dome", softness=1, rough=1, outline="natural", seed=248).height.smoothstep(0.35, 0.45)
cream = mix("#cfd3c4", "#e2e4d8", 0.5 * soft + 0.5 * d.tone)
material(relief=0.002, tile_size=0.6, base=surface(albedo=mix(mix(mix(cream, "#b98a57", (m.film * 1.3 + 0.35 * print_).clamp()), "#7a4022", print_ * 0.9), mix("#33302f", "#6b4a37", gr), nick), metallic=0, roughness=0.2 + 0.1 * soft + 0.6 * print_ + 0.4 * nick * (1 - print_), height=0.6 + 0.1 * print_ - 0.4 * nick + 0.03 * d.height))
