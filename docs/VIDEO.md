# Image sequences and movies

FormShot renders an animation frame by frame through the render queue and, when asked, encodes the frames into a movie with ffmpeg. This page covers the commands, how the frames run in the queue, the movie formats and the encoder each one uses, where ffmpeg comes from and the licences involved.

## Frame sequences: `anim.render`

`anim.render` takes every argument of `render.queue_add` (folder, name template, image format and its options, size, samples, passes, denoise, camera, device, overwrite, label) except `frame` and `project`, plus:

| Argument | Meaning |
| --- | --- |
| `frames` | `[first, last]`, frame numbers counted from 1 at the animation's start; the whole range when absent |
| `step` | render every step-th frame of the range (default 1) |
| `video` | `{format, fps?, quality?, keep_frames?, name?, folder?}`: encode a movie after the last frame |

Frame numbers are the animation's: frame 1 is its start, and the animation's `frame_times` give one time per frame from start to end at its frame rate, both ends included. With a step of 2 the files are numbered 1, 3, 5, ... so the numbers always say which frame a file holds.

**How frames run in the queue.** Each frame is one ordinary queue job, made through `queue_documents` from a copy of the document evaluated at the frame's time. Every frame therefore has its own progress, samples, device, cancel and files in `render.queue_list`, labelled `<label> frame 0007`; the queue renders them in order while the viewport keeps working, and the user's document is never changed. With `video`, one more job, the movie job, follows the frames: when the queue reaches it, it collects the beauty file of each frame job and runs ffmpeg. The movie job is cancelled when any of its frames was cancelled, fails with the frame's reason when one failed, and fails with a plain sentence if it is moved ahead of a frame that has not finished.

**Names.** Frames are named `{project}_{camera}_{frame}` by default, `{frame}` being four digits (`Chair_Front_0012.png`); any `render.queue_add` token works. The movie is named `<project>_<camera>.<format>` in the frames' folder unless `video.name` and `video.folder` say otherwise; an existing movie gets `_2`, `_3`, ... unless `overwrite` is set.

**Frames for a movie** are png (the default) or jpeg; a movie shows one camera, so `camera: "all"` is refused with `video`. Passes may be asked for; only the beauty goes into the movie. Unless `keep_frames` is true, the frame files are removed after the movie is written (they stay when the encode fails, so `video.encode` can try again).

**The animation.** The frame-sequence code reads the animation through one adapter, `timeline` in `native/crates/fsh-commands/src/ext/video.rs`, which answers the animation's frame rate, its frame times and the function that evaluates the document at a time (`fsh_scene::animation::{frame_times, evaluate}`). Keys, rigs and motion blur (see [`ANIMATION.md`](ANIMATION.md)) therefore show in every frame. A document with no keys and no rigs still has its timeline (0 to 5 seconds at 30 frames per second unless `anim.set` changed it), so it renders every frame of that range with the same picture: 151 frames by default. Render Animation warns before rendering when nothing moves; for one still, use Final Render or `render.queue_add`.

## The Render Animation dialog

Render Animation... (the Render menu and the command palette) opens a dialog that sets up `anim.render` and queues it. It is a dialog of its own, not a mode of Final Render; its settings are kept per machine.

- **Frames.** Every frame or a range (first, last), and a frame step. A line gives the count and the animation's length and rate, and warns when nothing in the animation moves.
- **Output size and samples.** Width, height, samples and a camera. Size, samples, passes and denoising are the document's own settings, the same ones Final Render edits, so a still and an animation never disagree. The Passes and Denoising sections are the same as in Final Render. The bit depth, quality and compression of the image file, and Replace files, come from Final Render's image file settings.
- **Image sequence.** PNG, JPEG, TIFF, OpenEXR or PSD, with a transparent background choice.
- **Movie.** A switch, the format (MP4, WebM, MOV (ProRes) or GIF), the animation's rate or a typed one, quality 1 to 100 and Keep frames. A movie needs PNG or JPEG frames: with TIFF, EXR or PSD the switch is off and the dialog says why. The dialog says before rendering when MP4 will fall back to MPEG-4 Part 2, that GIF has limits and that MP4 and WebM carry no transparency.
- **File names and folder.** The frame name (it must hold `{frame}`) with a preview, the movie name and the folder. The folder defaults to Final Render's folder, else `<project folder>/renders`; an unsaved project needs one typed. The footer gives the plan ("12 frames at 240 x 160, then an MP4") and the movie's path, or the reason the button is off.
- **Queueing.** The dialog queues through Final Render's `render.source` route with `open: false`, so the window's Draw measurements choice, overwrite and options apply (see [`OUTPUT.md`](OUTPUT.md) and [`MEASURE.md`](MEASURE.md)), then shows the render queue. The job label is `<project>, <camera> HH:MM`, and the engine adds ` frame NNNN` and ` movie`.

**Motion blur** has a section in Final Render (and a Motion Blur palette command): on or off, Shutter open as a fraction of a frame, the same value as a Shutter angle in degrees (0 to 360), and Shutter position (centred on the frame, opens at the frame, closes at the frame), with a line giving the open time in milliseconds at the animation's rate. It edits the `motion_blur` render setting described in `ANIMATION.md`.

### ffmpeg in the window

With the movie on, the dialog shows an ffmpeg block: whether ffmpeg was found, its path and how it was found (`FORMSHOT_FFMPEG`, the family's shared install or the PATH), the encoders it lists, and a licence sentence (a GPL build the person installed, the family's LGPL build, or for a missing ffmpeg the family build's LGPL note with the source address). When no ffmpeg is found, the block offers Download ffmpeg with the size from the published record, and Render Animation stays off with the reason in the footer until ffmpeg is downloaded or the movie is turned off. Nothing downloads by itself: the button calls the service (`POST /api/video/ffmpeg/fetch`), a progress row shows the stages (record, download, unpack, verify, done) while it runs, and the block updates when the file is installed. The state itself comes from `GET /api/video/ffmpeg`.

### Sequences in the queue

The queue shows a sequence as one row: the latest frame as its picture, the count, progress over all frames, frames rendered, failed and cancelled, time spent and left, and buttons to open it, cancel the rest, remove all and open the folder. Opening the row lists the frames, and the movie job follows as its own row: waiting, encoding with the encoder and percent, "MP4: name.mp4, encoded with libx264", or ffmpeg's error. A cancelled frame leaves "Not encoded: a frame was cancelled or the movie was." Sequences made from the command line or by an agent are grouped by their labels. One toast says when a whole sequence has finished or failed.

## Movies from frames on disk: `video.encode`

`video.encode {frames: {folder, pattern}, out, format?, fps?, quality?, alpha?, overwrite?, label?}` queues a movie job for frames already on disk. The pattern is a file name with one `{frame}` (digits) or one `*`; the matching files are taken in frame-number order. The format comes from `format` or from the extension of `out`. The job appears in `render.queue_list` like any other.

## What the movie job reports

A movie job lists `drew: "ffmpeg"`, the encoder in `backend` (for example `libx264` or `mpeg4`), one file with the pass `movie` (its path and size), and a note such as `H.264 (libx264) in mp4, 36 frames at 24 fps, 640x480; ffmpeg 6.1.1 (/usr/local/bin/ffmpeg, found through PATH)`. When a hardware encoder failed and the next one was used, the note says so. A failed encode carries the end of ffmpeg's own messages in its error.

ffmpeg writes `<movie>.part` (the container named explicitly), and the part file is renamed to the movie only when ffmpeg finishes, exactly as the queue does for images: a cancelled or failed job leaves no movie and no part file. The frames are handed to ffmpeg as a numbered sequence through hard links (copies where links are not possible) in a hidden staging folder beside the movie, removed afterwards.

## Formats and encoders

`ffmpeg -hide_banner -encoders` is read once per ffmpeg program, and the encoder is chosen per format:

| Format | Encoder, in order of preference | Picture |
| --- | --- | --- |
| mp4 | a hardware H.264 encoder that ffmpeg lists and that opens on this machine (h264_videotoolbox, h264_nvenc, h264_qsv, h264_amf, h264_mf, h264_vaapi; each listed one is tried once on two small frames), then libx264 when this ffmpeg has it, else MPEG-4 Part 2 (`mpeg4`) | yuv420p, even width and height, `+faststart` |
| webm | VP9 through libvpx-vp9 (constant quality, row multithreading) | yuv420p, even size |
| mov | ProRes through prores_ks: 422 LT below quality 40, 422 up to 89, 422 HQ from 90; 4444 with alpha for a transparent background | yuv422p10le (yuva444p10le with alpha), even size |
| gif | the GIF encoder with a palette generated from the frames (32 to 256 colours with the quality), looping | palette |

GIF stores each frame's delay in hundredths of a second, so a GIF plays at the nearest rate it can hold (24 fps is written as 4 hundredths, which players show at 25 fps); use MP4, WebM or MOV where the exact rate matters. Even sizes are made by cropping the last row or column, never by scaling. The frame rate is the animation's (divided by the step), written as ffmpeg's rational form (whole numbers as they are, 23.976, 29.97 and 59.94 as n*1000/1001).

**Quality** is one scale from 1 (smallest file) to 100 (best picture), default 80, mapped to each encoder: libx264 CRF 35 to 14, MPEG-4 Part 2 `q:v` 24 to 2, VP9 CRF 52 to 15, ProRes profile as above, hardware encoders a bit rate of 0.03 to 0.3 bits per pixel per frame, GIF the palette size and dither.

The family's ffmpeg has no libx264 (it is LGPL), so MP4 from it is H.264 only through a hardware encoder; without one it is MPEG-4 Part 2, which every player reads but which is larger at the same quality. WebM or MOV are better choices there.

## Where ffmpeg comes from

The engine runs ffmpeg as a separate program, never linked, and never downloads it. It looks, in order, at:

1. `FORMSHOT_FFMPEG`, the path of an ffmpeg program;
2. the Form family's install folder, `<data>/formcut-binaries/ffmpeg-<release>/ffmpeg-<triple>` (`<data>` is `~/Library/Application Support` on macOS, `%LOCALAPPDATA%` on Windows, `$XDG_DATA_HOME` or `~/.local/share` on Linux), the release FormShot pins (7.1.5-2) first, then any other installed release. Every Form app uses this folder and these names, so a build another Form app downloaded is used, and one FormShot downloads is shared;
3. `ffmpeg` on the PATH.

`video.ffmpeg` answers which one was found, its version, which of FormShot's encoders it lists, the encoder each format would use and the licence note of the build.

The service downloads the family build only when asked (`POST /api/video/ffmpeg/fetch` from the window, or `python -m app.routers.video fetch` in `backend/`), never on startup. It takes `ffmpeg-lgpl-<release>-<triple>.tar.gz` from the release `ffmpeg-<release>` of nodemode-dev/formai-binaries (then the older formcut-binaries address), or from the mirror named by `FORMCUT_FFMPEG_RELEASE` (a URL or a local folder holding the same files; it is then the only source). Every program, library and licence document is checked against its SHA-256 and size pinned in `backend/app/ffmpeg_fetch.py` (copied from the release's `ffmpeg-licence.json`) before anything is placed; one mismatch and nothing is installed. `GET /api/video/ffmpeg` reports the engine's view, the pinned release, the install and the download's progress; `GET /api/video/movie?path=` serves a finished movie.

## Command line

```
./formshot cli render model.glb out.mp4 --turntable 36
./formshot cli render scene.fshot frames.png --frames 1-48
./formshot cli render scene.fshot out.webm --quality 60 --keep-frames ./frames
```

An output ending in `.mp4`, `.webm`, `.mov` or `.gif` renders the frames into a hidden folder beside it and encodes the movie (`--fps`, `--quality`, `--keep-frames DIR` to keep the frames there). `--frames A-B` renders part of the range, as `<output>_<frame>` files for an image output. `--turntable N` adds a turntable of N frames to the working copy through `anim.turntable`.

## Licences

FormShot is Apache-2.0. The family's ffmpeg is LGPL-2.1-or-later (built with `--disable-gpl --disable-nonfree`), with libvpx and libopus under BSD-3-Clause and libva, libdrm and the hardware SDK headers under MIT. It is not shipped in the installer, is run only as a separate program, and its shared libraries sit beside it where they can be replaced. Its exact source is published with the release, and its licence texts are installed beside it. An ffmpeg the person installed keeps its own licence (`video.ffmpeg` says when it is a GPL build); FormShot only runs it. See `NOTICE.md`.
