# Corridor wall, 3 m across: white ribbed panels with rounded recesses, a waist band of light, dark kick strip with vents, small stencil marks
light = 0.6        # brightness of the light band
@pixel(units=12, out="z lamp dark id")
def wall(x, y):
    i = floor(x / 3)
    px = x - 3 * i - 1.5
    k = i % 4
    v = (y + 3) % 12
    z, lamp, dk = 0.7, 0, 0
    e = 1.5 - abs(px)
    rib = smoothstep(abs(px), 1.18, 1.26)
    z += 0.25 * rib - 0.12 * smoothstep(e, 0.05, 0.02)
    if v < 6.2:
        q = box(px, v - 3.3, 0.92, 2.35, 0.4)
        z -= 0.28 * smoothstep(q, 0.06, -0.06)
        if q < -0.1:
            if k % 2 == 0:
                q2 = box(px, v - 2.3, 0.62, 0.85, 0.12)
                z += 0.2 * smoothstep(q2, 0.03, -0.03)
                f = v * 5
                z -= 0.12 * smoothstep(abs(f - floor(f) - 0.5), 0.3, 0.2) * (abs(px) < 0.5) * (abs(v - 4.6) < 0.62)
                dk = max(dk, (abs(px) < 0.5) * (abs(v - 4.6) < 0.62) * smoothstep(abs(f - floor(f) - 0.5), 0.3, 0.2))
            else:
                f = (px + v) * 1.2
                z += 0.1 * smoothstep(abs(f - floor(f) - 0.5), 0.2, 0.26)
    elif v < 7.4:
        b = smoothstep(abs(v - 6.8), 0.24, 0.18) * smoothstep(abs(px), 1.2, 1.14)
        lamp = b
        z -= 0.25 * smoothstep(abs(v - 6.8), 0.4, 0.34) * smoothstep(abs(px), 1.24, 1.18)
    elif v > 10:
        dk = 1
        z += 0.16
        f = x * 2
        z -= 0.3 * smoothstep(abs(f - floor(f) - 0.5), 0.26, 0.2) * smoothstep(abs(v - 11), 0.55, 0.5)
    else:
        q = box(px, v - 8.7, 0.98, 0.85, 0.2)
        z -= 0.14 * smoothstep(abs(q), 0.06, 0.02)
        c = hypot(abs(px) - 0.8, abs(v - 8.7) - 0.66)
        z -= 0.1 * smoothstep(c, 0.09, 0.07)
        if k == 1 and abs(px) < 0.5 and abs(v - 8.7) < 0.3:
            f, g = floor(px * 10), floor(v * 10)
            dk = 0.7 * (rnd(f, g, 1211) > 0.5)
    z -= 0.3 * smoothstep(min(abs(v - 10), min(abs(v - 7.45), abs(v - 6.2))), 0.06, 0.03)
    return z, lamp, dk, 1 + k
s    = wall()
soft = fbm(freq=5, octaves=7, gain=0.62, seed=1212)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1213)
occ  = cavity(s.z, radius=0.012, strength=5)
scuff = scratches(count=120, length=(0.02, 0.1), width=0.0014, angle_spread=50, breakup=0.4, seed=1214)
wh   = mix("#c9ccca", "#e4e4de", soft) * (0.95 + 0.08 * fine)
col  = mix(mix(wh, "#393c40", s.dark), "#7d7b74", (1 - occ) * 0.6 + 0.2 * scuff)
material(relief=0.04, tile_size=3.0, base=surface(albedo=mix(col, "#eaf2ee", s.lamp), roughness=0.34 + 0.14 * fine + 0.2 * scuff, height=s.z - 0.01 * scuff, emissive="#d4f0ff" * s.lamp * light * 5))
