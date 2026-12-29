# Cyberpunk facade, 12 m across: night tower front with stacked windows, some lit warm, air boxes and pipes, glowing pink and cyan sign bars without letters, wet streaks
night = 0.6        # brightness of the signs
@pixel(units=16, out="z win lite sign hue box_")
def front(x, y):
    i, j = floor(x / 2), floor(y / 2)
    px, py = x - 2 * i - 1, y - 2 * j - 1
    k = i % 8 + 8 * (j % 8)
    z, wi, li, si, hu, bx = 0.4, 0, 0, 0, 0, 0
    z += 0.12 * smoothstep(abs(py + 0.92), 0.12, 0.08)
    w = 0.55 + 0.25 * (rnd(k, 1, 1531) > 0.5)
    e = min(w - abs(px), 0.62 - abs(py - 0.05))
    if e > 0:
        mu = smoothstep(min(abs(px), abs(py + 0.2)), 0.045, 0.03)
        wi = smoothstep(e, 0.05, 0.07) * (1 - mu)
        z -= 0.22 * wi - 0.08 * (e < 0.06)
        li = (rnd(k, 2, 1531) < 0.4) * (0.35 + 0.65 * rnd(k + 64 * (px > 0), 3, 1531))
        f = py * 9
        if rnd(k, 4, 1531) > 0.5:
            li *= 0.4 + 0.6 * smoothstep(abs(f - floor(f) - 0.5), 0.2, 0.3)
    if rnd(k, 5, 1531) > 0.62:
        e = min(0.42 - abs(px - 0.3), 0.27 - abs(py - 0.62))
        if e > 0:
            z, wi, li, bx = 0.85 - 0.1 * smoothstep(e, 0.04, 0), 0, 0, 1
            r = hypot(px - 0.18, py - 0.62)
            f = r * 14
            z -= 0.12 * smoothstep(abs(f - floor(f) - 0.5), 0.3, 0.2) * (r < 0.21)
    for n in range(2):
        c = 16 * rnd(n, 7, 1532)
        d = x - c
        d -= 16 * round(d / 16)
        if abs(d) < 0.12:
            z, wi, li, bx = 0.62 + 1.2 * sqrt(0.0144 - d * d), 0, 0, 1
    for n in range(6):
        cx, cy = 16 * rnd(n, 1, 1533), 16 * rnd(n, 2, 1533)
        d1, d2 = x - cx, y - cy
        d1 -= 16 * round(d1 / 16)
        d2 -= 16 * round(d2 / 16)
        hw, hh = 0.5, 1.7 + rnd(n, 3, 1533)
        if n % 3 == 2:
            hw, hh = 1.7, 0.42
        q = box(d1, d2, hw, hh, 0.08)
        if q < 0:
            z, wi, li, bx = 1.0, 0, 0, 0.6
            si = smoothstep(abs(q + 0.13), 0.06, 0.03)
            t = d2 * 1.9
            if n % 3 == 2:
                t = d1 * 1.9
            s = floor(t)
            u = t - s - 0.5
            v = min(hw, hh) * 0.5
            c = d1
            if n % 3 == 2:
                c = d2
            si = max(si, smoothstep(abs(u), 0.26, 0.2) * smoothstep(abs(c), v * (0.45 + 0.5 * rnd(s, n, 1534)), v * (0.3 + 0.5 * rnd(s, n, 1534))) * (q < -0.24))
            hu = (n % 3) / 2
    return z, wi, li, si, hu, bx
s    = front()
soft = fbm(freq=4, octaves=7, gain=0.63, seed=1535)
fine = fbm(freq=70, octaves=4, gain=0.8, seed=1536)
run  = aniso_noise(scale=(90, 4), octaves=5, gain=0.65, seed=1537)
wall = mix("#3c4048", "#62646c", 0.6 * soft + 0.4 * fine)
wall = mix(mix(wall, "#7a7c80", s.box_ * 0.6), "#2a2a2e", run.smoothstep(0.52, 0.68) * 0.55)
nh   = ramp(s.hue, [(0, "#ff2f8a"), (0.4, "#24d4f0"), (0.8, "#ffb02f")], interpolation="constant")
halo = (s.sign * 1.0).blur(0.018)
warm = mix("#ffb45a", "#c8dcf0", tile_random(tiles(count=(8, 8), gap=0, align="edge", seed=1538).id, seed=1539).value.smoothstep(0.6, 0.62))
gl   = mix("#26303c", warm, s.lite)
material(relief=0.03, tile_size=12.0, base=surface(albedo=mix(mix(wall, gl, s.win), mix(nh, "#f0e6ea", 0.4), s.sign), roughness=mix(0.55 - 0.3 * run.smoothstep(0.45, 0.65) + 0.15 * fine, 0.08, s.win), height=s.z, emissive=warm * s.win * s.lite * 1.3 + (nh * s.sign * 4 + nh * halo * 0.7 + "#ff4a9a" * halo * 0.25) * night))
