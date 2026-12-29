# Rainbow obsidian, 20 cm across: black glass that shows nested hoops of violet, green, gold and rose sheen, like oil in a bottle

sheen = 0.6        # strength of the colours
hoops = 5          # colour hoops from middle to edge (3 to 9)
@pixel(units=2, out="z id")
def hoop(x, y):
    best, who = 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 4) % 2, (j + 4) % 2
            me = 1 + u + 2 * v
            px, py = x - i - 0.5 - 0.6 * (rnd(u, v, 504) - 0.5), y - j - 0.5 - 0.6 * (rnd(u, v, 505) - 0.5)
            an = 6.2832 * rnd(u, v, 506)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            qx += 0.12 * fbm(x, y, 1, 1, 501, 3)
            r = max(abs(qx) + 0.35 * abs(qy), abs(qy) * 1.1 + 0.15 * abs(qx)) * 0.5 + 0.5 * hypot(qx, qy)
            r = r * (0.8 + 0.4 * rnd(u, v, 502)) + 0.03 * fbm(x, y, 0.3, 0.3, 503, 3)
            if r < best:
                best, who = r, me
    return best, who
h = hoop()
t = h.z * hoops + tile_random(h.id, seed=508).value
hue = ramp(fract(t), [(0, "#6a4a9c"), (0.2, "#3f6fae"), (0.38, "#3f9d86"), (0.55, "#9fae4a"), (0.7, "#d09a4a"), (0.85, "#b8566f"), (1, "#6a4a9c")])
gap = 0.5 + 0.5 * sin(6.2832 * (t * 3 + 0.2))
veil = fbm(freq=4, octaves=6, gain=0.55, seed=509)
d = fine_detail(size=0.02, specks=0.15, pits=0.02, seed=510)
glow = sheen * (0.35 + 0.65 * gap) * veil.smoothstep(0.28, 0.6) * (1.1 - h.z).clamp()
glass = mix("#1f1f22", hue, glow * 0.95) * (0.85 + 0.3 * d.tone)
material(relief=0.0004, tile_size=0.2, base=surface(albedo=glass, metallic=0, roughness=0.07 + 0.05 * d.tone, height=0.5 + 0.05 * d.height))
