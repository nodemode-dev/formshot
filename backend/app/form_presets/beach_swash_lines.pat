# Swash marks, 3 m across: overlapping scalloped lines of foam dust and mica where each wave stopped on the sand
fresh = 0.5        # wet sheen below the newest line
@pixel(units=1, out="line wet")
def swash(x, y):
    ln, wet = 0, 0
    for k in range(14):
        c = rnd(k, 1, 131) + 0.09 * noise(x, y * 0 + 0.3, 0.33, 0.5, 132 + k) + 0.05 * abs(noise(x, y * 0 + 0.7, 0.2, 0.5, 150 + k)) + 0.004 * noise(x, y, 0.02, 0.02, 170)
        f = y - c
        f -= floor(f)
        if f < 0.1 + 0.2 * rnd(k, 2, 131):
            ln *= 0.45
            ln = max(ln, smoothstep(f, 0.016 * (0.5 + rnd(k, 3, 131)), 0.002) * smoothstep(f, 0, 0.002))
            wet = k / 14
    return ln, wet
s    = swash()
sand = fbm(freq=128, octaves=5, gain=1.0, seed=181)
soft = fbm(freq=4, octaves=6, gain=0.55, seed=182)
spk  = fbm(freq=90, octaves=4, gain=0.95, seed=183).smoothstep(0.4, 0.55)
hole = scatter(count=130, size=0.0035, scale=(0.4, 1), softness=0.4, seed=184)
wet  = (s.wet - 0.35 + 0.4 * (soft - 0.5)).smoothstep(0, 0.6)
ln   = s.line * (0.35 + 0.65 * spk)
col  = mix("#c6ab80", "#97805c", wet) * (0.72 + 0.45 * sand)
col  = mix(col, mix("#5c4d3a", "#ece2cc", soft.smoothstep(0.42, 0.55)), ln * 0.85)
material(relief=0.01, tile_size=3, base=surface(albedo=col, roughness=0.85 - (0.3 + 0.6 * fresh) * 0.7 * wet, height=0.5 * soft + 0.22 * ln + 0.05 * s.wet - 0.15 * hole.height + 0.05 * sand))
