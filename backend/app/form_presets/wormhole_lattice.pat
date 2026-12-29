# Wormhole, 2 m across: grid of light bent down into round throats, rings crowd together toward the black middle, stars between the lines
glow = 0.6         # brightness of the lines
@pixel(units=2, out="ln depth")
def well(x, y):
    qx, qy, dp = x, y, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = i % 2, j % 2
            px, py = x - i - 0.5, y - j - 0.5
            s = 1
            if (a + b) % 2 == 1:
                s = 0.55
            r = hypot(px, py)
            w = 0.052 * s / (r * r + 0.018) * smoothstep(r, 0.98, 0.3)
            qx += px * w * 0.9
            qy += py * w * 0.9
            dp += w * 0.4
            t = 1.6 * s * smoothstep(r, 0.55, 0.0) ** 2
            qx += -py * t * 0.6
            qy += px * t * 0.6
    u, v = qx * 9, qy * 9
    fw = 0.045 + 0.12 * dp
    d = min(abs(u - round(u)), abs(v - round(v)))
    return smoothstep(d, fw + 0.05, fw * 0.5), dp
s    = well()
soft = fbm(freq=4, octaves=6, gain=0.6, seed=1521)
st   = scatter(count=900, size=0.002, scale=(0.3, 1), softness=1, outline="clean", seed=1522).height
dk   = s.depth.smoothstep(0.75, 1.1)
hue  = mix(mix("#3f7cff", "#a04cf0", s.depth.smoothstep(0.1, 0.45)), "#ff8a4a", s.depth.smoothstep(0.4, 0.85))
lit  = s.ln * (1 - dk) * (0.35 + 1.2 * s.depth.clamp())
sky  = mix("#262a44", "#3a3560", soft)
material(relief=0.05, tile_size=2.0, base=surface(albedo=mix(mix(sky, "#1f1f24", dk), mix(hue, "#efe8f4", 0.35), lit.clamp()), roughness=0.2 + 0.2 * soft, height=(1 - 0.75 * s.depth).clamp() * 0.8 + 0.03 * s.ln, emissive=(hue * lit * 2.6 + "#dfe6ff" * st * (1 - dk) * 1.6) * glow * 1.4))
