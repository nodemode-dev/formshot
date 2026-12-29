# Pressed tin ceiling, 1.2 m across: stamped squares with rosettes, beads and scrolls under layers of cream paint
@pixel(units=2, out="h")
def tin(x, y):
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    ax, ay = abs(px), abs(py)
    m = max(ax, ay)
    r, a = hypot(px, py), atan2(py, px)
    h = 0.25
    h += 0.35 * smoothstep(abs(m - 0.465), 0.025, 0.005)
    s = min(ax, ay) * 16 if m > 0.39 and m < 0.44 else 0.25
    f = (ax + ay - m) * 14
    if abs(m - 0.415) < 0.022:
        b = hypot((f - floor(f) - 0.5) / 14, m - 0.415)
        h = max(h, 0.25 + 0.4 * sqrt(max(1 - (b / 0.021) ** 2, 0)))
    pet = 0.17 + 0.045 * cos(8 * a) - r
    h += 0.4 * smoothstep(pet, 0, 0.05) * (0.75 + 0.25 * cos(8 * a))
    h += 0.3 * smoothstep(0.05 - r, 0, 0.03)
    h += 0.28 * smoothstep(abs(r - 0.275), 0.03, 0.006)
    q = hypot(ax - 0.32, ay - 0.32)
    w = atan2(ay - 0.32, ax - 0.32) / 6.2832
    c = q - 0.02 - 0.05 * (w + 0.5)
    h += 0.3 * smoothstep(abs(c), 0.018, 0.004) * smoothstep(q, 0.1, 0.07)
    return h
t    = repeat(tin().h, count=2)
layers_ = 0.5      # thickness of old paint
soft = fbm(freq=5, octaves=7, gain=0.65, seed=1)
h    = t.blur(0.0012 + 0.002 * 0.5)
k    = peel_off(height=h, amount=0.03, size=0.025, rough=0.7, seed=2)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=3)
dirt = (1 - h).smoothstep(0.35, 0.8) * soft.smoothstep(0.4, 0.7)
col  = mix(mix("#d8ceb4", "#efe7d1", 0.5 * soft + 0.5 * fine), "#8f7f60", dirt * 0.5)
material(relief=0.018, tile_size=1.2, base=surface(albedo=mix(col, mix("#6a4a36", "#9a765a", fine), k.gone), roughness=0.42 + 0.12 * fine + 0.3 * k.gone, height=h + layers_ * 0.06 * soft + 0.03 * k.height))
