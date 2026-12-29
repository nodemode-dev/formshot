# Snowflake obsidian, 15 cm across: black glass with grey-white frost flowers of cristobalite, feathery at their edges

flakes = 0.6       # how many frost flowers
@pixel(units=6, out="z id ray")
def frost(x, y):
    best, who, ry = 9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            me = 1 + u + 6 * v
            px, py = x - i - 0.5 - 0.9 * (rnd(u, v, 475) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, 476) - 0.5)
            an = 6.2832 * rnd(u, v, 477)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r = hypot(qx, qy)
            th = atan2(qy, qx)
            arm = noise(th * 2.8648, me * 3.7, 0.5, 1, 471) + 0.7 * noise(th * 2.8648 + 1.1 * r, me * 5.3, 0.2, 1, 472)
            z = r / ((0.1 + 0.36 * rnd(u, v, 473) ** 1.4) * (1 + 0.32 * arm)) + 0.25 * fbm(x, y, 0.2, 0.2, 474, 4)
            if z < best:
                best, who, ry = z, me, arm
    return best, who, ry
f = frost()
some = (flakes + 0.2 - tile_random(f.id, seed=479).value).smoothstep(0, 0.02)
d = fine_detail(size=0.02, specks=0.3, pits=0.03, seed=480)
fuzz = fbm(freq=60, octaves=5, gain=0.75, seed=481)
snow = some * (1.05 - f.z + 0.7 * (fuzz - 0.5)).smoothstep(0, 0.3)
flow = fbm(freq=3, octaves=6, gain=0.5, seed=482)
glass = mix("#1e1f21", "#303236", flow) * (0.8 + 0.4 * d.tone)
grey = mix("#8d9091", "#c9cbc8", (0.5 + 0.3 * f.ray + 0.5 * (fuzz - 0.5)).clamp()) * (0.75 + 0.5 * d.tone)
grey = mix(grey, "#6e7173", (0.3 - f.z).smoothstep(0, 0.2) * 0.6)
material(relief=0.0006, tile_size=0.15, base=surface(albedo=mix(glass, grey, snow), roughness=0.06 + 0.14 * snow + 0.05 * d.tone, height=0.5 + 0.08 * d.height + 0.06 * snow))
