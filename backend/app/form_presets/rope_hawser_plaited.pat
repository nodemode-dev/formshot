# Plaited mooring hawser, 50 cm across: fat eight-strand square plait in pairs, white nylon with a blue marker yarn, harbour mooring line
grimy = 0.35       # quay dirt
fluffy = 0.3       # loose fibres
@pixel(units=3, out="height id ply mark")
def hawser(x, y):
    i = floor(x)
    a = (x - i - 0.5) * 2.05
    best, me, ply, mk = 0, 0, 0, 0
    for n in range(6):
        t = y * 1.0 + n / 6.0 + 0.3333 * i
        s = 1 - 2 * (n % 2)
        q = t - floor(t)
        c = s * (q * 2.4 - 1.2)
        d = (a - c) * 0.62 / 0.3
        e = 1 - d * d
        env = 1 - a * a
        if e > 0 and env > 0:
            z = 0.32 * sqrt(e) + 0.5 * sqrt(env) + 0.13 * cos(3.14159 * 3 * (q - 0.5) + (0 if s > 0 else 3.14159))
            if z > best:
                best, me, ply = z, 1 + i + 3 * n + 30 * (floor(t) % 3), sin(24 * (a * s * 0.35 + d * 0.3) + 6 * d)
                mk = 1 if n == 2 and abs(d - 0.1) < 0.28 else 0
    return best, me, ply, mk
k    = hawser()
r    = tile_random(k.id, seed=1112).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1113)
hair = scratches(count=700, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1114)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix(mix(mix("#a09c92", "#e6e2d6", (0.3 * r + 0.3 * fuzz + 0.2 * k.ply + 0.4 * k.height).clamp()), "#2f5f9a", k.mark), "#5d5748", grimy * fbm(freq=6, octaves=7, gain=0.7, seed=1115).smoothstep(0.42, 0.68))
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#e8e4d8", hair * fluffy * 0.5)
material(relief=0.1, tile_size=0.5, base=surface(albedo=mix("#3a3835", rope, on), roughness=0.7 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on))
