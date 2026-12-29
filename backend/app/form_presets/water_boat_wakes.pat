# Boat wakes, 120 m across: long feathered V waves behind two boats crossing on blue water, churned white trail in the middle
churn = 0.6        # white water behind the boats
boats = [(0.8, 0.76, 0.75, 0.85), (0.24, 0.8, 2.4, 0.75)]
@pixel(units=1, out="h foam hull")
def wake(x, y):
    h, fo, hull = 0, 0, 0
    for i, (bx, by, t, L) in enumerate(boats):
        for ox in range(-1, 2):
            for oy in range(-1, 2):
                dx, dy = x - bx + ox, y - by + oy
                u = -(dx * cos(t) + dy * sin(t))
                v = dy * cos(t) - dx * sin(t) + 0.03 * u * u * (i - 1)
                hull = max(hull, smoothstep(hypot(u * 0.35, v), 0.009, 0.007))
                if u > -0.01 and u < L:
                    fade = (1 - clamp(u / L, 0, 1) ** 3) * smoothstep(u, -0.01, 0.02)
                    arm = 0.3 * u
                    g = abs(v)
                    if g < arm + 0.03:
                        w1 = cos(6.28318 * (u * 0.5 + g * 1.1) / 0.045)
                        h += fade * w1 * smoothstep(g, arm - 0.12, arm - 0.02) * smoothstep(g, arm + 0.02, arm) * 0.8
                        w2 = cos(6.28318 * (u - 0.9 * g * g / (u + 0.05)) / 0.04)
                        h += 0.3 * fade * w2 * smoothstep(g, arm, arm * 0.6)
                    wd = 0.007 + 0.022 * u
                    fo = max(fo, fade * smoothstep(g + 0.006 * noise(x, y, 0.03, 0.03, 161), wd, wd * 0.3))
                    fo = max(fo, 0.6 * fade * fade * smoothstep(abs(g - arm), 0.008, 0) * smoothstep(u, 0.45, 0))
    return h, fo, hull
s    = wake()
fz   = fbm(freq=50, octaves=6, gain=0.75, seed=162)
r1   = warp(waves(shape="sine", freq=(13, 29)), amount=0.04, freq=5, octaves=3, seed=163)
r2   = fbm(freq=26, octaves=3, gain=0.5, seed=164)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=165)
fo   = (s.foam * (0.4 + 0.8 * churn) + 0.7 * (fz - 0.5) * s.foam.smoothstep(0, 0.2)).smoothstep(0.25, 0.6)
col  = ramp(0.5 * soft + 0.12 * r2 + 0.3 * s.h + 0.17, [(0.25, "#1f4a63"), (0.5, "#2c6480"), (0.75, "#4d8ba0")])
col  = mix(mix(col, "#e8edec", fo), "#f0eee8", s.hull)
material(relief=0.006, tile_size=120, base=surface(albedo=col, roughness=0.08 + 0.4 * fo, height=0.5 + 0.7 * s.h + 0.05 * r1 + 0.12 * r2 + 0.2 * fo + 1.2 * s.hull))
