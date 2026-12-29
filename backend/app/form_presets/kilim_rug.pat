# Flat-woven kilim, 1 m across: stepped diamonds in madder, indigo and ivory, ribbed wool, dyes that shift from batch to batch
abrash = 0.5       # shifts in the dye from row to row
@pixel(units=48, out="color id rib")
def kilim(x, y):
    i, j = floor(x), floor(y * 2) / 2
    cx, cy = abs(i % 24 - 11.5), abs(j % 24 - 12)
    d = floor((cx + floor(cy / 1.5) * 1.5) / 3)
    col = "#d8cbb0"
    if d < 1:
        col = "#b8862f"
    elif d < 2:
        col = "#24344f"
    elif d < 3:
        col = "#d8cbb0"
    elif d < 5:
        col = "#8e2f28"
    elif d < 6:
        col = "#24344f"
    elif d > 6:
        col = "#5b3a26"
    f = y * 5 - floor(y * 5)
    return col, 1 + d + 10 * floor(j * 2), sqrt(max(1 - ((f - 0.5) / 0.55) ** 2, 0))
k    = kilim()
warp_ = waves(shape="sine", freq=(48, 0))
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
batch = aniso_noise(scale=(1, 26), octaves=3, gain=0.6, seed=3)
walk = fbm(freq=3, octaves=7, gain=0.66, seed=4)
wool = k.color * (0.55 + 0.25 * k.rib + 0.4 * fuzz) * (1 + abrash * (batch - 0.5))
material(relief=0.0045, tile_size=1.0, base=surface(albedo=mix(wool, "#9d8d76", walk.smoothstep(0.55, 0.8) * 0.3), roughness=0.94, height=0.4 * k.rib * (0.6 + 0.4 * warp_) + 0.35 * warp_ + 0.2 * fuzz))
