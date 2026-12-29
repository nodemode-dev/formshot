# Papier mache, 30 cm across: strips of torn newspaper glued over each other, grey lines of print going every way, wrinkles, dried paste
paste = 0.4        # shiny dried paste
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=8, out="height id edge ink")
def strips(x, y):
    top, me, ee, ik = 0, 0, 1, 0
    for k in range(26):
        an = 3.1416 * rnd(k, 1, 217)
        dx, dy = x - 8 * rnd(k, 2, 226), y - 8 * rnd(k, 3, 234)
        dx -= 8 * round(dx / 8)
        dy -= 8 * round(dy / 8)
        u, v = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
        e = min(0.62 + 0.3 * rnd(k, 4, 3) - abs(v), 1.7 + 1.1 * rnd(k, 5, 3) - abs(u)) + 0.09 * sin(u * 7 + k) * sin(u * 3.1 + 2 * k) + 0.05 * sin((u + v) * 17 + k)
        if e > 0:
            top, me, ee = k + 1, k + 1, e
            s = v * 5 if rnd(k, 6, 3) > 0.3 else u * 5
            t = u if rnd(k, 6, 3) > 0.3 else v
            ln = floor(s)
            f = s - ln - 0.5
            wd = floor(t * 1.9 + 5 * rnd(ln + 50, k, 7))
            ik = smoothstep(abs(f), 0.27, 0.2) * (rnd(wd + 90, ln + 50, k) > 0.16) * smoothstep(abs(fract(t * 1.9 + 5 * rnd(ln + 50, k, 7)) - 0.5), 0.46, 0.4) * smoothstep(noise(x, y, 0.055, 0.055, 9), -0.3, 0.05)
            if rnd(k, 7, 3) > 0.8:
                ik = 0.45 * (fract(s * 1.5) > 0.3)
    return top / 30, me, ee, ik
p    = strips()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=245)
fine = fbm(freq=110, octaves=4, gain=0.9, seed=252)
wr   = warp(fbm(freq=9, octaves=5, gain=0.6, mode="ridged", seed=261), amount=0.04, seed=269)
r    = tile_random(p.id, seed=280).value
rim  = p.edge.smoothstep(0.1, 0.0)
sheet = mix("#a89d84", "#e6e2d6", 0.75 * r + 0.15 * fine + 0.15 * soft)
gl   = (soft - 0.6 + 0.35 * paste).smoothstep(0, 0.12)
material(relief=0.009, tile_size=0.3, base=surface(albedo=(mix(mix(sheet, "#4b4a4a", p.ink * 0.85), "#ece8dc", rim * 0.6) * (1 - 0.1 * gl)) * (1 - 0.4 * vary * tile_random(p.id, seed=287).value),
    roughness=0.85 - 0.45 * gl, height=(0.5 * p.height + 0.25 * wr + 0.18 * r - 0.08 * rim + 0.05 * fine) * (0.4 + 1.2 * depth)))
