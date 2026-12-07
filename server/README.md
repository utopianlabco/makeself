# TupiTube Server Makeself Packaging

This folder contains scripts to generate a Linux self-extracting installer (`.run`) for TupiTube Server using the local `makeself.sh` copy.

## Files

- `build-installer.sh`: Builds the `.run` installer from an installed server prefix.
- `install.sh`: Embedded startup script executed by the `.run` archive at install time.

## Prerequisites

- A ready-to-package server installation tree (default: `/usr/local/tupitube.server`).
- A TupiTube Desk installation containing bundled dependencies at `lib/external`.
- `makeself.sh` available at `../makeself.sh`.

## Build installer

From this directory:

```sh
./build-installer.sh \
  --source-prefix /path/to/tupitube.desk \
  --version 0.2.24
```

Notes:
- `--source-prefix` now points to the TupiTube Desk installation path used by the server launcher.
- The server payload source remains `/usr/local/tupitube.server` by default (override with `--server-prefix` only if needed).

The archive is generated at:

- `dist/tupitube-server-<version>-linux-x64.run`

## Install on target machine

By default, the installer creates `tupitube.server` in the same directory where the `.run` file is executed.

```sh
sh tupitube-server-0.2.24-linux-x64.run -- \
  --with-tupitube /usr/local/tupitube.desk \
  --prefix tupitube.server
```

Runtime dependencies are resolved from:

- `tupitube.desk/lib/external`

To install elsewhere, pass `--prefix /custom/path/tupitube.server`.

If destination is not empty, add `--force`.
