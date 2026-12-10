#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MAKESELF_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
MAKESELF_BIN="$MAKESELF_DIR/makeself.sh"

SERVER_PREFIX="/usr/local/tupitube.server"
OUTPUT_DIR="$SCRIPT_DIR/dist"
VERSION=""
COMPRESS_OPT="--xz"
LABEL="TupiTube Server Installer"
TARGET_PREFIX_DEFAULT=""
DESK_PREFIX_DEFAULT="/usr/local/tupitube.desk"

usage() {
    cat <<EOF
Usage: $0 [options]

Create a self-extracting TupiTube Server installer using local makeself.

Options:
    --source-prefix PATH      TupiTube Desk install prefix used by the server launcher
                                                        (default: /usr/local/tupitube.desk)
    --server-prefix PATH      Source server install prefix to package
                                                        (default: /usr/local/tupitube.server)
  --output-dir PATH         Destination folder for .run file
                            (default: makeself/server/dist)
  --version VALUE           Version string for archive name and label
                            (default: YYYY.MM.DD)
  --label TEXT              Custom archive label
  --gzip|--xz|--zstd        Compression mode (default: --xz)
    --target-prefix PATH      Default install prefix used by embedded installer
                                                        (default: execution-dir/tupitube.server)
  --help                    Show this help

Example:
    $0 --source-prefix /path/to/tupitube.desk \
         --version 0.2.24
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --source-prefix)
            DESK_PREFIX_DEFAULT="$2"; shift 2 ;;
        --source-prefix=*)
            DESK_PREFIX_DEFAULT="${1#*=}"; shift ;;
        --server-prefix)
            SERVER_PREFIX="$2"; shift 2 ;;
        --server-prefix=*)
            SERVER_PREFIX="${1#*=}"; shift ;;
        --output-dir)
            OUTPUT_DIR="$2"; shift 2 ;;
        --output-dir=*)
            OUTPUT_DIR="${1#*=}"; shift ;;
        --version)
            VERSION="$2"; shift 2 ;;
        --version=*)
            VERSION="${1#*=}"; shift ;;
        --label)
            LABEL="$2"; shift 2 ;;
        --label=*)
            LABEL="${1#*=}"; shift ;;
        --target-prefix)
            TARGET_PREFIX_DEFAULT="$2"; shift 2 ;;
        --target-prefix=*)
            TARGET_PREFIX_DEFAULT="${1#*=}"; shift ;;
        --gzip|--xz|--zstd)
            COMPRESS_OPT="$1"; shift ;;
        --help|-h)
            usage; exit 0 ;;
        *)
            echo "Unknown option: $1" >&2
            usage
            exit 1 ;;
    esac
done

if [ ! -x "$MAKESELF_BIN" ]; then
    echo "Missing makeself executable: $MAKESELF_BIN" >&2
    exit 1
fi

if [ -z "$VERSION" ]; then
    VERSION=$(date +%Y.%m.%d)
fi

if [ ! -d "$DESK_PREFIX_DEFAULT" ]; then
    echo "TupiTube Desk prefix does not exist: $DESK_PREFIX_DEFAULT" >&2
    exit 1
fi

if [ ! -d "$DESK_PREFIX_DEFAULT/lib/external" ]; then
    echo "Missing Desk external runtime directory: $DESK_PREFIX_DEFAULT/lib/external" >&2
    exit 1
fi

if [ ! -d "$SERVER_PREFIX" ]; then
    echo "Server prefix does not exist: $SERVER_PREFIX" >&2
    exit 1
fi

if [ ! -f "$SCRIPT_DIR/install.sh" ]; then
    echo "Missing installer startup script: $SCRIPT_DIR/install.sh" >&2
    exit 1
fi

WORK_DIR="$SCRIPT_DIR/.work"
PAYLOAD_DIR="$WORK_DIR/tupitube-server-installer"
ROOT_DIR="$PAYLOAD_DIR/root"
ARCHIVE_NAME="tupitube-server-${VERSION}-linux-x64.run"
ARCHIVE_PATH="$OUTPUT_DIR/$ARCHIVE_NAME"

copy_required_plugin() {
    rel_path="$1"
    src="$DESK_PREFIX_DEFAULT/bin/$rel_path"
    dst="$ROOT_DIR/bin/$rel_path"

    if [ ! -f "$src" ]; then
        echo "Missing required Qt plugin in desk prefix: $src" >&2
        exit 1
    fi

    mkdir -p "$(dirname "$dst")"
    cp -L "$src" "$dst"
}

rm -rf "$PAYLOAD_DIR"
mkdir -p "$ROOT_DIR" "$OUTPUT_DIR"

cp -a "$SERVER_PREFIX"/. "$ROOT_DIR"/

# Bundle Desk external runtime dependencies so the server can run on clean hosts.
mkdir -p "$ROOT_DIR/lib/external"
cp -a "$DESK_PREFIX_DEFAULT/lib/external"/. "$ROOT_DIR/lib/external"/

# Bundle image format plugins in the server bin layout, mirroring desk runtime layout.
copy_required_plugin "imageformats/libqsvg.so"
copy_required_plugin "imageformats/libqgif.so"
copy_required_plugin "imageformats/libqwbmp.so"
copy_required_plugin "imageformats/libqjpeg.so"
copy_required_plugin "imageformats/libqtga.so"
copy_required_plugin "imageformats/libqtiff.so"
copy_required_plugin "imageformats/libqwebp.so"
copy_required_plugin "imageformats/libqico.so"
copy_required_plugin "imageformats/libqicns.so"

cp "$SCRIPT_DIR/install.sh" "$PAYLOAD_DIR/install.sh"
chmod +x "$PAYLOAD_DIR/install.sh"

cat > "$PAYLOAD_DIR/installer.defaults" <<EOF
TARGET_PREFIX_DEFAULT=$TARGET_PREFIX_DEFAULT
DESK_PREFIX_DEFAULT=$DESK_PREFIX_DEFAULT
EOF

"$MAKESELF_BIN" \
    "$COMPRESS_OPT" \
    --sha256 \
    --nox11 \
    "$PAYLOAD_DIR" \
    "$ARCHIVE_PATH" \
    "$LABEL $VERSION" \
    ./install.sh

echo "Installer created: $ARCHIVE_PATH"
