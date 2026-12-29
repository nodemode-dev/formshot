# Pivot irrigation circles, 1000 m across: round fields of green, gold and bare soil in the desert, wheel tracks and pie slices, from above
crop = 0.6         # share of green fields
@pixel(units=5, out="inn id ring sect road ang")
def pivot(x, y):
    gx, gy = floor(x), floor(y)
    a, b = gx % 5, gy % 5
    dx, dy = x - gx - 0.5, y - gy - 0.5
    r = hypot(dx, dy)
    th = atan2(dy, dx) / 6.28318 + 0.5
    q = rnd(a, b, 31)
    cut = 1
    if q > 0.8:
        cut = smoothstep(abs(th - rnd(a, b, 32) * 0.7 - 0.15), 0.14, 0.145)
    n = 1 if q < 0.45 else (2 if q < 0.62 else 4)
    s = floor((th + 0.13 * floor(3 * rnd(a, b, 33))) * n) % n
    rd = smoothstep(min(0.5 - abs(dx), 0.5 - abs(dy)), 0.014, 0.008)
    arm = smoothstep(abs(dx * sin(q * 40) - dy * cos(q * 40)), 0.006, 0.003) * smoothstep(dx * cos(q * 40) + dy * sin(q * 40), 0, 0.01)
    return smoothstep(r, 0.468, 0.462) * cut, 1 + a + 5 * b + 25 * s, 0.5 + 0.5 * cos(r * 6.28318 * 15), arm, rd, th
p    = pivot()
r, k = tile_random(p.id, seed=34).value, tile_random(p.id, seed=35).value
d    = fine_detail(size=0.012, specks=0.4, pits=0.2, seed=36)
soft = fbm(freq=6, octaves=9, gain=0.7, seed=37)
var  = fbm(freq=16, octaves=5, gain=0.6, seed=38)
grn  = ramp(k, ["#3f6b34", "#5b8443", "#2f5a37", "#7c9a4c"])
dry  = ramp(k, ["#b89f5f", "#a57f52", "#c7b57c", "#8c6a4c"])
fie  = mix(dry, grn, (crop - r).smoothstep(0, 0.02)) * (0.72 + 0.3 * var + 0.25 * d.tone)
fie  = mix(fie, fie * 0.78, p.ring.smoothstep(0.8, 0.98))
fie  = mix(fie, "#d9d6cc", p.sect * 0.8)
sand = palette(colors=[(0, "#c2a378"), (0.5, "#d0b48a"), (1, "#ad8f67")], size=0.18, seed=39) * (0.6 + 0.35 * d.tone + 0.45 * soft)
col  = mix(mix(sand, "#e2d3b4", p.road * 0.7), fie, p.inn)
material(relief=0.0025, tile_size=1000, base=surface(albedo=col, roughness=0.92, height=0.3 + 0.35 * p.inn + 0.1 * p.ring * p.inn + 0.25 * soft * (1 - p.inn) + 0.1 * d.height))
