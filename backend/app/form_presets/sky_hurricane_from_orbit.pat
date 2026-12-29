# Hurricane from orbit, 1000 m across: white spiral of cloud arms round a clear eye above blue sea, towers casting shadows
arms = 0.55        # how closed the cloud arms are
@pixel(units=1, out="d eye wall")
def storm(x, y):
    dx, dy = x - 0.5, y - 0.5
    r = hypot(dx, dy) * (1 + 0.05 * noise(x, y, 0.3, 0.3, 61))
    a = atan2(dy, dx)
    t = 2.7 * log(r + 0.035)
    out_ = smoothstep(r, 0.5, 0.4)
    u, v = dx * cos(t) - dy * sin(t), dy * cos(t) + dx * sin(t)
    n = fbm(u + 0.5, v + 0.5, 0.16, 0.16, 62, 6, 0.6)
    sp = 0.5 + 0.5 * cos(2 * (a + t) + 1.4 * n) + 0.3 * cos(5 * (a + t * 1.1) + 2 * n)
    d = 0.55 * sp + 0.45 * n + 0.95 * smoothstep(r, 0.3, 0.05) - 0.4 * smoothstep(r, 0.18, 0.42)
    far = fbm(x, y, 0.16, 0.1, 63, 6, 0.6) * 0.9 - 0.15
    e = smoothstep(r, 0.026, 0.017)
    return mix(far, d, out_) - 1.6 * e, e, smoothstep(abs(r - 0.036), 0.016, 0)
s    = storm()
puff = warp(fbm(freq=40, octaves=5, gain=0.62, mode="billow", seed=64), amount=0.008, freq=12, octaves=2, seed=65)
d    = s.d + 0.45 * (puff - 0.4)
cl   = (d - 0.35 + 0.35 * arms).smoothstep(0, 0.55)
h    = cl * (0.35 + 0.35 * puff + 0.3 * d.clamp(0, 1.4)) + 0.2 * s.wall
sha  = (h.offset(shift=(0.006, 0.006)) - h).clamp()
soft = fbm(freq=5, octaves=6, gain=0.6, seed=66)
sea  = ramp(soft, [(0.3, "#1f4368"), (0.7, "#2f668c")])
col  = mix(sea, mix("#b5c0ca", "#f0f0ee", (0.35 + 0.8 * h).clamp()), cl) * (1 - 0.9 * sha).clamp(0.5, 1)
material(relief=0.035, tile_size=1000, base=surface(albedo=col, roughness=mix(0.2, 0.92, cl), height=h))
