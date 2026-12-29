# Frayed old rope, 16 cm across: worn out manila ropes, strands coming apart, broken yarns and tufts of fibre standing off, grey and gold
frayed = 0.6       # how far the rope has come apart
@pixel(units=4, out="height id ply wear")
def old(x, y):
    w = x + 0.13 * sin(3.14159 * y / 2 + 1) + 0.12 * noise(x, y, 1.6, 1.6, 1131)
    best, me, ply, we = 0, 0, 0, 0
    i = floor(w)
    a = w - i - 0.5
    bad = smoothstep(noise(i * 1.0, y, 3, 1.3, 1132), -0.15, 0.45) * frayed
    for n in range(4):
        s = y * 1.5 + 0.5 * i + a * (1.5 - 0.5 * bad) + 0.3 * bad * noise(x, y, 0.5, 0.7, 1133)
        m = floor(s) + n - 1
        c = m + 0.5 + 0.35 * bad * (rnd(m % 6, i % 4, 1134) - 0.5)
        f = (s - c) / (0.5 - 0.12 * bad)
        e = a / (0.48 + 0.1 * bad * noise(x, y, 0.2, 0.3, 1135))
        if abs(f) < 1 and abs(e) < 1:
            yarnz = 0.5 + 0.5 * sin(6.2832 * (2 * f + 2.5 * a) + 5 * bad * noise(x, y, 0.35, 0.35, 1136))
            z = sqrt(1 - e * e) * (0.5 + 0.38 * sqrt(1 - f * f)) + 0.13 * yarnz * (0.4 + bad)
            if z > best:
                best, me, ply, we = z, 1 + (m % 6) + 6 * (i % 4), yarnz, bad
    return best, me, ply, we
k    = old()
r    = tile_random(k.id, seed=1137).value
fuzz = fbm(freq=130, octaves=5, gain=1.0, seed=1138)
fine = warp(aniso_noise(scale=(160, 60), octaves=4, gain=0.9, seed=1139), amount=0.03, freq=12, octaves=3, seed=1140)
h1   = scratches(count=1600, length=(0.04, 0.16), width=0.0014, angle_spread=130, curve=0.8, seed=1141)
h2   = scratches(count=2200, length=(0.02, 0.12), width=0.001, angle_spread=180, curve=1.0, seed=1142)
torn = k.wear.blur(0.02)
rope = mix("#6d5f49", "#c9ae7e", (0.3 * r + 0.3 * fuzz + 0.3 * k.ply + 0.25 * k.height).clamp()) * (0.4 + 0.65 * k.height)
rope = mix(rope, "#9c968a" * (0.5 + 0.7 * fine), 0.45 * fbm(freq=5, octaves=6, gain=0.7, seed=1143).smoothstep(0.4, 0.65))
tuft = (h1 * (0.25 + torn) + 0.6 * h2 * (0.3 + torn)).clamp()
material(relief=0.05, tile_size=0.16, base=surface(albedo=mix(mix(rope, "#25201a", 1 - k.height.smoothstep(0.02, 0.15)), "#dcc69a", tuft * 0.8), roughness=0.92, height=k.height + 0.06 * fine * torn + 0.14 * tuft + 0.03 * fuzz))
