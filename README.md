# Droidloom in Docker

Run Android apps on a headless Linux server and use them from your browser.

This image packages [Droidloom](https://github.com/denialwm/droidloom), which runs
Android 17 directly on the host's kernel, together with a headless Wayland desktop
and a web viewer. Android draws on the host's GPU, which stays available to other
containers.

> [!WARNING]
> Droidloom is an early preview, and this container needs `privileged: true`: it
> has full control over the host. Only run it on a machine where you accept that.

## Requirements

- x86_64 Linux with cgroup v2 and Docker Compose
- An Intel or AMD GPU (`/dev/dri`). NVIDIA is not supported by this image.
- A kernel with binderfs, nftables, and EROFS or ext4
- About 8 GB of disk space and 4 GB of memory

Developed and tested on Unraid 7.4 with an Intel HD 630. Reports from other systems
are welcome.

## Quick start

```sh
mkdir droidloom && cd droidloom
curl -fLO https://raw.githubusercontent.com/byzeni/droidloom-docker/main/compose.yaml
echo "WEB_PASSWORD=choose-a-password" > .env
echo "GAPPS=true" >> .env # optional: Google Play
docker compose up -d && docker compose logs -f
```

The first start downloads Android (about 900 MB, plus 460 MB for Google Play) and
takes a few minutes. Then open <http://localhost:6080> and sign in as `droid` with
your password. **Apps** in the bottom left lists the installed apps.

## Settings

| Variable | Default | |
|---|---|---|
| `WEB_PASSWORD` | required | Password for the web viewer |
| `GAPPS` | `false` | Install Google Play and Play services |
| `ADB_PUBLIC_KEY` | | Your adb key, see [ADB](#adb) |
| `ADB_CONTROL` | `false` | Let adb tools see and touch apps, see [ADB](#adb) |
| `RESOLUTION` | `1600x900` | Size of the desktop |
| `DPI` | | Android's screen density. A higher one makes everything larger; some apps choose their layout by it |
| `FPS` | `30` | Refresh rate of the desktop. Apps draw no faster, so a lower one saves CPU |

**Choose `GAPPS` before the first start.** Android keeps the choice it was set up
with, and changing it means starting over with an empty `data` folder.

Everything is stored in `./data`.

## Remote access

Both ports only listen on the host itself, because the viewer has no encryption.
Reach them through an SSH tunnel, or put a reverse proxy with HTTPS in front:

```sh
ssh -NL 6080:localhost:6080 -L 5555:localhost:5555 user@server
```

## Installing apps

Use Google Play, or install APKs from the command line:

```sh
docker cp app.apk droidloom:/data/home/
docker exec -u droid droidloom droidloomctl install /data/home/app.apk
```

If Google Play says the device is not certified, get its ID and
[register it with Google](https://www.google.com/android/uncertified):

```sh
docker exec -u droid droidloom droidloomctl google-id
```

## ADB

Android only accepts keys it knows. Add yours to `.env` and run `docker compose up -d`:

```sh
echo "ADB_PUBLIC_KEY='$(cat ~/.android/adbkey.pub)'" >> .env
```

Then `adb connect localhost:5555` works as usual. Several keys go on separate lines.

Containers on the same Docker network reach it as `droidloom:5555`, without a
published port. To run several, give each its own name, data folder and ports, and
the same key.

Droidloom shows apps without drawing them in Android, so `screencap` returns a black
picture, and it does not let Android have input devices. Tools that need either, for
example for UI tests, work with `ADB_CONTROL=true`:

- Android draws the apps itself, which costs some performance.
- adb can create touchscreens through `/dev/uinput`. Other containers do not get
  them, but the host's kernel does, so only give the key to people you trust with
  the host.
- `screenrecord` works even if the host's kernel has no DMA-BUF heaps, which Android's
  encoders need. It then records the desktop with 15 pictures per second, as raw
  H.264 only (`--output-format=h264`). scrcpy still needs a kernel with these heaps.
- Apps open in full screen. Press F11 in the web viewer to show the task bar.

## Updating

```sh
docker compose pull && docker compose up -d
```

Your apps and data are kept. `latest` is the newest tested release. `edge` follows
new Droidloom versions automatically, but nobody has tested those images yet.

## Troubleshooting

```sh
docker compose logs                                      # setup
docker exec droidloom journalctl -b                      # desktop and Android services
docker exec -u droid droidloom droidloomctl logs -n 200  # Android
```

- **There is no sound** in the web viewer. VNC does not carry audio.
- **Some apps refuse to run** outside a certified phone. This project does not hide
  the environment from them, and requests to do so will be closed.

## How it works

The container runs systemd with a headless [sway](https://swaywm.org),
[wayvnc](https://github.com/any1/wayvnc), [noVNC](https://novnc.com) and Droidloom.
Droidloom's programs are part of the image. The Android images and Google apps are
downloaded from Droidloom's releases on first start and verified against pinned
checksums.

Android's images use EROFS. If the host's kernel does not support it, as on Unraid,
they are converted to ext4.

A daily workflow checks for new Droidloom releases, updates
[`droidloom.env`](droidloom.env) and publishes a new `edge` image. CI cannot boot
Android, so `latest` only moves once a version has been tested on real hardware.

## License

[MIT](LICENSE) for the files in this repository. Droidloom is GPL-3.0-or-later, and
the other bundled software keeps its own license. Google apps are proprietary and
not part of the image. This project is not affiliated with Droidloom or Google.
