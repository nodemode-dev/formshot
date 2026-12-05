# Render Farm

The render farm shares the pictures of one project between machines. The machine you work on (the dispatcher) packs the open project once, sends it to each worker (a machine running `formshot-engine worker`), gives the workers one job each, and writes every picture that comes back into one folder. A job is one picture: a shot, a configuration of the configurator, a frame of the animation or the current view. A worker renders with the same code as `formshot-engine render`, so a farm picture equals the local render of the same job. The full description is `docs/FARM.md` in the repository, with `docs/CLI.md` for the subcommands.

The farm is native only: the browser build has no farm, and the window says so when its engine has none.

## Set it up

One farm token is shared by every machine of the farm. Make it once and carry it to the others:

```sh
# on the machine you work on
formshot-engine farm token create
formshot-engine farm token export /media/usb/farm.token
# on every worker machine
formshot-engine farm token import /media/usb/farm.token
formshot-engine worker --bind 192.168.1.20
```

`farm token status` prints an 8-digit fingerprint that is the same on every machine of one farm; the token itself is never printed, logged or sent. Delete the exported file once every machine has imported it. The Render Farm window does the same with Create Token, Import and Export.

A worker listens on 127.0.0.1 unless you give it the machine's address with `--bind`. It is the one socket in FormShot that may face a network, and only by that flag. Put workers on a network you trust.

## Send a batch

From the command line, with the project saved:

```sh
formshot-engine farm workers 192.168.1.20,192.168.1.21
formshot-engine farm submit chair.fshot --workers 192.168.1.20,192.168.1.21 --all-shots --out /renders/chair
```

`--all-configs`, `--frames 1-48 --step 2` and `--current` choose other jobs; `--name`, `--width`, `--height`, `--samples`, `--format png|jpeg|exr` and the rest are described in `docs/CLI.md`.

From the window: Render > Render Farm... lists the workers (add one by its address) and the batches, and its form, or Render on farm in the Final Render window, sends the open document. The size, samples, format and folder come from the Final Render window. Each batch shows its jobs with the worker, the progress and a state chip, a Cancel and an Open Folder.

## What happens

The dispatcher keeps one connection per worker and gives each worker as many jobs as it has slots. A worker that lacks the bundle asks for it once and unpacks it into a cache that keeps the most recently used bundles up to 4096 MB (`FORMSHOT_FARM_CACHE_MB` changes the limit). Each picture arrives into a part file and is renamed to its name only when whole, so a name never holds half a picture. A worker that drops hands its jobs back; a job gets three tries. A worker that answers with another token is shown as Refused, and one that does not answer as Unreachable and is tried again after 1, 2, 4 seconds and so on up to every 30.

The bundle holds the saved project and every file it names from outside (textures, an environment picture, an OpenColorIO config and its LUTs, a kept CAD source), so a worker renders without the files on your disk. A file that cannot be found is reported as missing and the worker renders without it, as a local render would.

## Security

Every connection is sealed: a handshake with fresh X25519 keys and HKDF over the shared secret and the token, then ChaCha20-Poly1305 records. A machine without the token cannot finish the handshake, and a changed, replayed, reordered or cut record closes the connection. The token file is readable by you only. A worker writes only into its cache and spool folders and unpacks a bundle only after checking every path, link, size and hash. Anyone who holds the token can send a worker projects to render, so share it only with machines you control.

## Limits

- One job is one picture on one worker; a single large still is not split between machines.
- PNG, JPEG and OpenEXR stills only: no passes, movies, TIFF or PSD from the farm.
- No discovery or relay: workers are added by address. One shared token, no per-machine keys.
- The worker's version is shown and not compared; run the same build on every machine.
- The window cannot start a worker, set a file-name template, or keep a batch after the engine quits.
- It has run as separate processes on loopback addresses and in a headless browser against a stand-in, on Linux, with no graphics card. The builders did not run it on two separate machines, on Windows or macOS, or with a GPU job.
