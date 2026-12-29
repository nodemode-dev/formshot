# Broken pottery sherds, 30 cm across: curved pieces of old pots in a heap, glazed, striped, blue-lined and plain red, raw broken edges
dirt = 0.4         # soil on the pieces
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t s")
def sherds(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(2):
                q = 653 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                e = 9
                for m2 in range(5):
                    g = 1.2566 * m2 + 0.8 * rnd(u, v, q + 5 + m2)
                    e = min(e, 0.34 + 0.24 * rnd(u, v, q + 9) + 0.14 * rnd(m2, u + 5 * v, q + 9) - (a * cos(g) + b * sin(g)))
                if e > 0:
                    t = rnd(u, v, q + 10)
                    s = smoothstep(e, 0.045, 0.03)
                    h = 0.06 + 0.6 * z + 0.2 * (1 - (b * 1.2) ** 2) + 0.3 * (rnd(u, v, q + 11) - 0.5) * a + 0.24 * (rnd(u, v, q + 12) - 0.5) * b - 0.05 * s
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = sherds()
r    = tile_random(p.id, seed=663).value
body = mix("#b0623d", "#d2a57c", r)
@pixel(units=5, out="mark")
def paint_(x, y):
    k = fract(p.t * 7.3)
    if k < 0.35:
        v = p.b * 7 + 3 * k
        return smoothstep(abs(v - round(v)), 0.24, 0.16)
    if k < 0.6:
        v = p.b * 4 + 0.35 * sin(p.a * 14)
        return smoothstep(abs(v - round(v)), 0.16, 0.08)
    if k < 0.75:
        v, w = p.a * 6, p.b * 6
        return smoothstep(hypot(v - round(v), w - round(w)), 0.26, 0.18)
    return 0
q    = paint_()
glaze = ramp(p.t, [(0, "#e6dfce"), (0.32, "#b5673f"), (0.5, "#5d8a72"), (0.64, "#dcd9cc"), (0.8, "#6b3d24"), (0.92, "#d3a13f")], interpolation="constant")
ink  = ramp(p.t, [(0, "#2f5291"), (0.32, "#ead9b8"), (0.5, "#2f5445"), (0.64, "#7a3524"), (0.8, "#d9b36b"), (0.92, "#6b3a1c")], interpolation="constant")
shiny = (p.t - 0.32).smoothstep(0, 0.01) * (0.5 - p.t).smoothstep(0, 0.01)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=673)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=683)
soil = (0.6 * soft + 0.45 * fine - 0.72 + 0.35 * dirt).smoothstep(0, 0.12)
material(relief=0.06, tile_size=0.3, base=surface(albedo=(mix(mix(mix(glaze, ink, q.mark * 0.9) * (0.88 + 0.15 * fine), body, p.s), "#75583f", max(soil * 0.75, p.height.smoothstep(0.15, 0.03)))) * (1 - 0.4 * vary * tile_random(p.id, seed=693).value),
    roughness=mix(0.15 + 0.5 * shiny, 0.9, max(p.s, soil)), height=(p.height + 0.01 * fine + 0.01 * soil) * (0.4 + 1.2 * depth)))
