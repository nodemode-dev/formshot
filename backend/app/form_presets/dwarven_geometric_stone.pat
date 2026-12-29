# Dwarven carved stone, 1.5 m across: square blocks cut into deep stepped angles that lock together, granite grey with bronze fillets, chisel tracks
bronze = 0.5       # width of the bronze lines
@pixel(units=2, out="lev e gold")
def cutv(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    if (i + j) % 2 > 0.5:
        px, py = py, -px
    m = max(abs(px), abs(py))
    q = max(abs(px + py), abs(px - py)) * 0.7071
    d1 = 0.5 - m
    s = max(m, q * 1.12)
    lv, e = 1, d1
    lv = 1 - (s < 0.42) * 1
    e = min(e, abs(s - 0.42))
    arm = max(abs(px) - 0.075, abs(py) - 0.34)
    arm2 = max(abs(abs(px) - 0.21) - 0.055, abs(py) - 0.2)
    arm3 = max(abs(px) - 0.27, abs(abs(py) - 0.145) - 0.055)
    f = min(max(m - 0.3, 0.215 - m), max(abs(px) + abs(py) - 0.2, 0.09 - m))
    f = min(f, max(min(abs(px), abs(py)) - 0.03, max(m - 0.36, 0.2 - m)))
    if f < 0:
        lv = 2
    e = min(e, abs(f))
    g = max(abs(px), abs(py)) - 0.06
    if g < 0 and f < 0:
        lv = 0.5
    e = min(e, abs(g) + (f > 0) * 9)
    if d1 < 0.02:
        lv = 0
    return lv, e, smoothstep(abs(s - 0.445), 0.004 + 0.012 * bronze, 0.002 + 0.012 * bronze)
c    = cutv()
d    = fine_detail(size=0.03, specks=0.6, pits=0.4, cracks=0.15, seed=941)
chis = warp(aniso_noise(scale=(50, 12), octaves=3, gain=0.6, seed=942), amount=0.02, freq=6, seed=943)
nick = (fbm(freq=20, octaves=5, gain=0.65, seed=944) - 0.62 + 0.0 * d.tone).smoothstep(0, 0.05) * (0.03 - c.e).smoothstep(0, 0.02)
edge_ = (0.012 - c.e).smoothstep(0, 0.012)
st   = palette(colors=[(0, "#6f6d6a"), (0.5, "#807c76"), (0.8, "#5f6064"), (1, "#8f8778")], size=0.2, seed=945) * (0.55 + 0.9 * d.tone)
st   = mix(st, "#3a3836", (1 - (c.lev / 2)).clamp() * 0.45)
st   = mix(st, "#b0aa9e", edge_ * c.lev.smoothstep(1.5, 2) * 0.5)
g    = (c.gold * (1 - nick)).threshold(0.5)
fine = fbm(freq=50, octaves=4, gain=0.75, seed=946)
material(relief=0.05, tile_size=1.5, base=surface(albedo=mix(st, mix("#b08447", "#d8b06c", fine), g), roughness=mix(0.84, 0.32 + 0.2 * fine, g), height=0.36 * c.lev * (1 - 0.3 * nick) + 0.05 * chis + 0.04 * d.height - 0.1 * edge_ + 0.04 * g, metallic=g))
