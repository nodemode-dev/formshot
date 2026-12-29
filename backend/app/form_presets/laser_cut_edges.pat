# Laser-cut sheet edges, 9 cm across: a stack of laser-cut steel blanks seen edge on, fine upright striae, blue and straw heat tint, beads of dross below
dross = 0.5        # beads hanging from the lower edge
@pixel(units=7, out="height id t bead")
def form(x, y):
    x, y = x, (y + 0.4) % 7
    j = floor(y)
    sh = 7 * rnd(j, 5, 852)
    t = y - j
    p = x * 11 + sh * 11 + 0.5 * noise(x, y, 0.3, 4, 859)
    k = floor(p)
    w = abs(2 * (p - k) - 1)
    q = (x + sh) * 3
    i = floor(q)
    b = rnd(i % 21, j, 866)
    d = hypot((q - i - 0.5) / 3, (t - 0.86) * 1.1) / (0.06 + 0.1 * b)
    drop = sqrt(max(1 - d * d, 0)) * (b < 0.15 + 0.7 * dross)
    e = min(t - 0.06, 0.86 - t)
    z = smoothstep(e, 0, 0.03) * (0.55 + 0.25 * rnd(j, 2, 873) + 0.09 * w * smoothstep(t, 0.75, 0.2) * (0.5 + 0.5 * rnd(k % 77, j, 880)))
    return max(z, 0.85 * drop), 1 + j, t, drop
m    = form()
grit = fbm(freq=100, octaves=3, gain=0.9, seed=887)
on   = m.height.threshold(0.25)
heat = m.t + 0.16 * (fbm(freq=8, octaves=5, gain=0.6, seed=894) - 0.5)
tint = ramp(heat, [(0.05, "#c9c7c0"), (0.35, "#cdbd96"), (0.52, "#a98a9c"), (0.65, "#8295c4"), (0.85, "#8f979e")])
material(relief=0.05, tile_size=0.09, base=surface(albedo=mix("#2a2a2b", mix(tint, "#8a8784", m.bead.smoothstep(0, 0.3)) * (0.85 + 0.25 * grit), on), metallic=on, roughness=0.26 + 0.16 * grit + 0.15 * m.bead, height=m.height + 0.02 * grit))
