# Larvikite, 40 cm across: dark Norwegian feldspar in boat-shaped crystals, each with its own blue and silver flash and fine inner lines

flash = 0.55       # how many crystals catch the light
@pixel(units=9, out="edge id a b")
def grain(x, y):
    f1, f2, who, ba, bb = 9, 9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 18) % 9, (j + 18) % 9
            me = 1 + u + 9 * v
            px, py = x - i - 0.5 - 0.9 * (rnd(u, v, 101) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, 102) - 0.5)
            an = 6.2832 * rnd(u, v, 103)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            w = hypot(qx * 0.62, qy * 1.25)
            if w < f1:
                f2, f1, who, ba, bb = f1, w, me, qx, qy
            elif w < f2:
                f2 = w
    return f2 - f1, who, ba, bb
g = grain()
d = fine_detail(size=0.012, specks=0.35, pits=0.05, seed=104)
r, s = tile_random(g.id, seed=105).value, tile_random(g.id, seed=106).value
lines = 0.5 + 0.5 * sin(g.b * 130 + 2 * fbm(freq=12, octaves=4, seed=107))
glow = (1 - 2.6 * abs(g.b + 0.25 * (s - 0.5)) - 0.5 * abs(g.a)).clamp().pow(0.7) * (flash + 0.12 - r).smoothstep(0, 0.12)
base_ = mix("#25282b", "#474c50", 0.6 * s + 0.4 * d.tint)
lit = ramp(s, [(0, "#4d78a8"), (0.5, "#7fa3c4"), (0.8, "#b9c6cf"), (1, "#5f8f9d")])
stone = mix(base_, lit * (0.7 + 0.4 * lines), glow) * (0.65 + 0.7 * d.tone)
seam = (0.05 - g.edge).smoothstep(0, 0.05)
stone = mix(stone, "#1f2022", 0.6 * seam)
material(relief=0.0005, tile_size=0.4, base=surface(albedo=stone, roughness=0.2 - 0.12 * glow + 0.08 * d.tone, height=0.5 + 0.1 * d.height + 0.04 * r))
