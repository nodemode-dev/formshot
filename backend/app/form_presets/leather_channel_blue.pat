# Channelled blue leather, 40 cm across: padded level channels, wide and narrow in turn, with stitched seams
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.55       # shine
gr   = 0.4 + 0.6 * worley(scale=70, bend=0.6, seed=37).border.smoothstep(0, 0.15)
@pixel(units=1, out="pad seam thread")
def channels(x, y):
    u = (y * 4) % 1
    w = 0.68
    a = u / w
    if u > w:
        a = (u - w) / (1 - w)
    e = min(a, 1 - a)
    s = x * 56 - floor(x * 56)
    return sqrt(min(e * 2, 1)), smoothstep(e, 0.03, 0.0), smoothstep(abs(e - 0.055), 0.014, 0.006) * (abs(s - 0.5) < 0.32)
q    = channels()
soft = fbm(freq=4, octaves=8, gain=0.64, seed=41)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=42)
rub  = (soft.smoothstep(0.45, 0.7) * q.pad.smoothstep(0.6, 1) * worn).clamp()
hide = mix("#1e3a52", "#35607f", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#5e89a5", rub)
hide = mix(hide * (1 - 0.5 * q.seam), "#5e89a5", q.thread * 0.8)
material(relief=0.025, tile_size=0.4, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.88 * q.pad + 0.035 * gr + 0.05 * q.thread))
