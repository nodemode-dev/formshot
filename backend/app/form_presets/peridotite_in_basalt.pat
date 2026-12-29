# Olivine nodules in basalt, 25 cm across: lumps of sparkling apple-green olivine carried up from the deep in black bubbly lava

lumps = 0.7        # how many green lumps
@pixel(units=3, out="z id")
def lump(x, y):
    best, who = 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 6) % 3, (j + 6) % 3
            me = 1 + u + 3 * v
            px, py = x - i - 0.5 - 0.7 * (rnd(u, v, 844) - 0.5), y - j - 0.5 - 0.7 * (rnd(u, v, 845) - 0.5)
            an = 6.2832 * rnd(u, v, 846)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r0 = 0.22 + 0.32 * rnd(u, v, 841)
            z = max(abs(qx) * 0.92, abs(qy) * (1.1 + 0.5 * rnd(u, v, 842))) * 0.5 + 0.5 * hypot(qx, qy * 1.2) + 0.1 * fbm(x, y, 0.5, 0.5, 843, 4)
            z = z / r0
            if z < best:
                best, who = z, me
    return best, who
l = lump()
on = (1 - l.z).smoothstep(0, 0.03) * (lumps + 0.05 > tile_random(l.id, seed=848).value)
g = worley(scale=52, bend=0.3, seed=849)
one, two = tile_random(g.id, seed=850).value, tile_random(g.id, seed=851).value
v = worley(scale=30, bend=0.4, seed=852)
hole = (0.3 - v.f1).smoothstep(0, 0.1) * (tile_random(v.id, seed=853).value > 0.62) * (1 - on)
d = fine_detail(size=0.02, specks=0.45, pits=0.25, seed=854)
olive = ramp(one, [(0, "#8fa83e"), (0.35, "#a9bf57"), (0.6, "#c3cf7c"), (0.78, "#6e8a35"), (0.9, "#2f5a34"), (0.95, "#33302c")], interpolation="constant") * (0.7 + 0.6 * two)
lava = mix("#2f2e30", "#4a4749", d.tint)
stone = mix(lava, olive, on) * (0.62 + 0.76 * d.tone)
material(relief=0.02, tile_size=0.25, base=surface(albedo=stone, roughness=mix(0.84, 0.16 + 0.3 * two, on) + 0.08 * d.tone, height=0.5 + 0.12 * d.height + on * 0.16 * two - 0.4 * hole))
