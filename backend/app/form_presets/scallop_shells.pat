# Scallop shells, 25 cm across: fans of rounded ribs layered like tiles, coral, plum, butter and white with growth bands
bands = 0.6        # strength of the growth bands
@pixel(units=4, out="height id rib r")
def fans(x, y):
    best, me, rb, rr = 0, 0, 0, 0
    for k in range(3):
        j = floor(y * 1.5) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 4, j % 6
            dx, dy = x - i - 0.5 - 0.5 * (j % 2) - 0.08 * (rnd(u, v, 2281) - 0.5), y - (j + 0.08 * rnd(u, v, 2282)) / 1.5
            r = hypot(dx, dy) / 1.06
            an = atan2(dx, dy) / 1.02
            wave_ = 0.5 + 0.5 * cos(an * 6.2832 * 6)
            lim = (0.95 + 0.035 * wave_) * (1 - 0.1 * an * an)
            if dy > 0 and abs(an) < 1 and r < lim:
                f = r / lim
                z = 0.1 + 0.5 * f + 0.2 * (1 - an * an) * (1 - 0.4 * f) + 0.13 * sqrt(wave_) * smoothstep(f, 0, 0.3) - 0.12 * smoothstep(f, 0.93, 1) + 0.05 * rnd(u, v, 2283)
                if z > best:
                    best, me, rb, rr = z, 1 + u + 4 * v, wave_, f
    return best, me, rb, rr
s    = fans()
r    = tile_random(s.id, seed=2291).value
q    = tile_random(s.id, seed=2292).value
fine = fbm(freq=80, octaves=5, gain=0.8, seed=2293)
hue  = ramp(r, [(0, "#d9694a"), (0.25, "#efc48a"), (0.45, "#8f4a68"), (0.6, "#efe6d6"), (0.8, "#e08a7a"), (1, "#a8583a")], interpolation="constant")
@pixel(units=1, out="tone fine_")
def growth(x, y, f=s.r, q=q):
    k = f * 7 + 0.4 * noise(x, y, 0.1, 0.1, 2294)
    return rnd(floor(k) , floor(q * 50), 2295), 0.5 + 0.5 * sin(f * 130)
g    = growth()
col  = mix(hue, mix(hue * 0.6, "#efe4d2", g.tone.smoothstep(0.45, 0.55)), bands * 0.6) * (0.68 + 0.25 * s.rib + 0.16 * fine)
material(relief=0.075, tile_size=0.25, base=surface(albedo=col, roughness=0.42 + 0.15 * fine, height=s.height + 0.012 * g.fine_ + 0.015 * fine))
