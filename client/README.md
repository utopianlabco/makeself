# TupiTube Desk Makeself Packaging

This folder contains scripts to generate a Linux self-extracting installer (`.run`) for TupiTube Desk using the local `makeself.sh` copy.

The generated package bundles only the required external runtime libraries from:

- Qt (`--with-qt`)
- FFmpeg (`--with-ffmpeg`)
- QuaZIP (`--with-quazip`)
- libsndfile (`--with-libsndfile`)

Only libraries detected as required by recursive `ldd` analysis are copied.

## Files

- `build-installer.sh`: Builds the `.run` installer from an installed desk prefix.
- `install.sh`: Embedded startup script executed by the `.run` archive at install time.

## Prerequisites

- A ready-to-package desk installation tree (default: `/usr/local/tupitube.desk`).
- `makeself.sh` available at `../makeself.sh`.

## Build installer

From this directory:

```sh
./build-installer.sh \
  --source-prefix /usr/local/tupitube.desk \
  --version 0.2.24 \
  --with-qt /home/xtingray/Qt5/5.15.2/gcc_64/lib \
  --with-ffmpeg /usr/local/ffmpeg/lib \
  --with-quazip /usr/local/quazip/lib \
  --with-libsndfile /usr/local/libsndfile/lib
```

The archive is generated at:

- `dist/tupitube-desk-<version>-linux-x64.run`

## Install on target machine

By default, the installer creates `tupitube.desk` in the same directory where the `.run` file is executed.

```sh
sh tupitube-desk-0.2.24-linux-x64.run -- \
  --prefix tupitube.desk
```

To install elsewhere, pass `--prefix /custom/path/tupitube.desk`.

## Notes

- The build step writes a manifest of bundled dependencies to `external-libs.manifest` inside the installer payload.
- The installed launcher uses bundled libraries from `lib/external` first.
