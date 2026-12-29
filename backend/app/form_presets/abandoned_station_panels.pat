# Abandoned station, 2.4 m across: once white wall panels streaked with rust from every bolt, one torn open to show pipes and ribs, peeling numbers strip, mould
decay = 0.55       # rust and dirt
@pixel(units=6, out="z bolt_ gone e strip")
def pan(x, y):
    i, j = floor(x / 2), floor(y / 3)
    k = i % 3 + 3 * (j % 2)
    px, py = x - 2 * i - 1, y - 3 * j - 1.5
    e = min(0.97 - abs(px), 1.47 - abs(py))
    e = min(e, (2.44 - 0.22 - abs(px) - abs(py)) * 0.7071)
    z = 0.62 * smoothstep(e, 0, 0.035)
    fr = e + 0.0
    z -= 0.07 * smoothstep(abs(e - 0.32), 0.05, 0.02)
    bt = smoothstep(hypot(abs(px) - 0.82, abs(abs(py) - 0.7) - 0.6), 0.06, 0.045)
    z += 0.1 * bt
    st = smoothstep(abs(py - 0.35), 0.17, 0.155) * (e > 0.02)
    go = 0
    if k == 1 or k == 3:
        t = hypot(px * 1.15, py * 0.8) - 0.72 + 0.3 * noise(x, y, 0.7, 0.7, 1541) + 0.14 * noise(x, y, 0.2, 0.2, 1542)
        go = smoothstep(t, 0.02, -0.02)
        rim = smoothstep(abs(t - 0.05), 0.07, 0.0)
        z += 0.1 * rim
        f = (px + 0.1) * 2.6
        q = f - floor(f) - 0.5
        inn = 0.05 + 0.32 * sqrt(max(1 - (q / 0.36) ** 2, 0)) * (abs(q) < 0.36)
        if abs(py - 0.1) < 0.13:
            inn = 0.42 - 0.6 * abs(py - 0.1)
        z = mix(z, inn, go)
    return z, bt, go, e, st
s    = pan()
soft = fbm(freq=4, octaves=8, gain=0.65, seed=1543)
fine = fbm(freq=60, octaves=4, gain=0.82, seed=1544)
src  = max(s.bolt_, max((0.03 - s.e).smoothstep(0, 0.02), (s.gone.blur(0.004) - s.gone).clamp() * 2))
run  = trickle(src, length=0.2, spacing=0.012, chance=0.75 * decay + 0.1, width=0.006, seed=1545).out
rst  = (0.9 * run + src * 0.7 + 0.9 * (soft - 0.62 + 0.18 * decay) + 0.25 * (fine - 0.5)).smoothstep(0.12, 0.5)
pit  = (rst + 0.4 * (fine - 0.5)).smoothstep(0.45, 0.6)
pnt  = mix("#a9ada4", "#cfd0c4", 0.6 * soft + 0.4 * fine)
pl   = peel_off(density=s.strip, amount=0.35, size=0.03, seed=1546)
pnt  = mix(pnt, "#b8652c", s.strip * (1 - pl.gone) * 0.9)
rc   = palette(colors=["#6a3318", "#8f4a20", "#4a2a1c", "#a8622c"], size=0.06, seed=1547) * (0.7 + 0.6 * fine)
ins  = mix("#3a3836", "#7c6a58", s.z.smoothstep(0.1, 0.4)) * (0.8 + 0.4 * fine)
material(relief=0.035, tile_size=2.4, base=surface(albedo=mix(mix(mix(pnt, rc, max(rst * 0.75, pit)), "#5c6048", (soft - 0.6).smoothstep(0, 0.2) * decay * 0.6), ins, s.gone), roughness=0.5 + 0.35 * max(rst, s.gone) + 0.08 * fine, height=s.z - 0.05 * pit * (1 - s.gone) + 0.015 * fine))
