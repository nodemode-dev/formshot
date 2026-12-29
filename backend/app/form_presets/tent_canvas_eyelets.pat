# Tent canvas, 80 cm across: proofed olive-drab cotton with a flat seam, a row of brass eyelets in a hem and tide marks from old rain
stains = 0.5       # rings of old rain
@pixel(units=8, out="ring hole hem edge")
def hem(x, y):
    q = y - 5.2
    n = floor(x / 2)
    r = hypot(x - 2 * n - 1, q - 0.55)
    ring = sqrt(max(1 - ((r - 0.23) / 0.085) ** 2, 0))
    on = smoothstep(q, 0, 0.03) * smoothstep(q, 1.1, 1.07)
    st = smoothstep(abs(abs(q - 0.55) - 0.46), 0.022, 0.01) * smoothstep(abs(x * 9 - floor(x * 9) - 0.5), 0.36, 0.28)
    return ring, r < 0.155, on, st
e    = hem()
s    = sewn_seam(count=1, at=0.2, direction="across", kind="felled", width=0.02, rows=2, stitch=0.006, thread=0.002, pucker=0.6, rough=0.4, seed=679)
f    = folded(count=(3, 3), fold=0.0, rumple=0.55, crumple=0.35, stiff=0.5, seed=425)
gx, gy = aniso_noise(scale=(260, 60), octaves=3, gain=0.8, seed=614), aniso_noise(scale=(60, 260), octaves=3, gain=0.8, seed=749)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=436)
tide = warp(fbm(freq=3, octaves=3, gain=0.5, seed=68), amount=0.03, freq=12, octaves=4, seed=463)
ring_ = (1 - abs(tide - 0.56) * 28).clamp() + 0.4 * tide.smoothstep(0.56, 0.62)
body = mix("#5a5b3d", "#7f7e57", 0.45 * gx + 0.45 * gy + 0.1 * soft) * (0.88 + 0.24 * soft)
body = mix(body, "#3f3d2b", (ring_ * stains * 0.6).clamp())
body = mix(body, "#a99f74", (s.thread + e.edge).clamp())
body = mix(mix(body, "#c49a4e", e.ring.threshold(0.05)), "#24231d", e.hole)
material(relief=0.02, tile_size=0.8, base=surface(albedo=body, metallic=e.ring.threshold(0.05), roughness=mix(0.84 + 0.1 * gx, 0.34 + 0.1 * soft, e.ring.threshold(0.05)), height=0.6 * f.height + 0.12 * s.height + 0.08 * e.hem + 0.1 * e.ring - 0.2 * e.hole + 0.02 * (gx + gy)))
