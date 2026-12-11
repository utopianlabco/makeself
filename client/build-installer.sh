#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MAKESELF_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
MAKESELF_BIN="$MAKESELF_DIR/makeself.sh"

SOURCE_PREFIX="/usr/local/tupitube.desk"
OUTPUT_DIR="$SCRIPT_DIR/dist"
VERSION=""
COMPRESS_OPT="--xz"
LABEL="TupiTube Desk Installer"
TARGET_PREFIX_DEFAULT=""
QT_LIB_DEFAULT="/home/xtingray/Qt5/5.15.2/gcc_64"
FFMPEG_LIB_DEFAULT="/usr/local/ffmpeg/lib"
QUAZIP_LIB_DEFAULT="/usr/local/quazip/lib"
LIBSNDFILE_LIB_DEFAULT="/usr/local/libsndfile/lib"

usage() {
    cat <<EOF
Usage: $0 [options]

Create a self-extracting TupiTube Desk installer using local makeself.

Options:
  --source-prefix PATH      Source install prefix to package
                            (default: /usr/local/tupitube.desk)
  --output-dir PATH         Destination folder for .run file
                            (default: makeself/client/dist)
  --version VALUE           Version string for archive name and label
                            (default: YYYY.MM.DD)
  --label TEXT              Custom archive label
  --gzip|--xz|--zstd        Compression mode (default: --xz)
  --target-prefix PATH      Default install prefix used by embedded installer
                            (default: execution-dir/tupitube.desk)
    --with-qt PATH            Qt root path or lib directory (default: /home/xtingray/Qt5/5.15.2/gcc_64)
  --with-ffmpeg PATH        Default FFmpeg library directory for launcher
  --with-quazip PATH        Default QuaZIP library directory for launcher
  --with-libsndfile PATH    Default libsndfile library directory for launcher
  --help                    Show this help

Example:
  $0 --source-prefix /usr/local/tupitube.desk \
    --version 0.2.24 \
     --with-ffmpeg /usr/local/ffmpeg/lib
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --source-prefix)
            SOURCE_PREFIX="$2"; shift 2 ;;
        --source-prefix=*)
            SOURCE_PREFIX="${1#*=}"; shift ;;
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
        --with-qt)
            QT_LIB_DEFAULT="$2"; shift 2 ;;
        --with-qt=*)
            QT_LIB_DEFAULT="${1#*=}"; shift ;;
        --with-ffmpeg)
            FFMPEG_LIB_DEFAULT="$2"; shift 2 ;;
        --with-ffmpeg=*)
            FFMPEG_LIB_DEFAULT="${1#*=}"; shift ;;
        --with-quazip)
            QUAZIP_LIB_DEFAULT="$2"; shift 2 ;;
        --with-quazip=*)
            QUAZIP_LIB_DEFAULT="${1#*=}"; shift ;;
        --with-libsndfile)
            LIBSNDFILE_LIB_DEFAULT="$2"; shift 2 ;;
        --with-libsndfile=*)
            LIBSNDFILE_LIB_DEFAULT="${1#*=}"; shift ;;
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

if [ ! -d "$SOURCE_PREFIX" ]; then
    echo "Source prefix does not exist: $SOURCE_PREFIX" >&2
    exit 1
fi

if [ ! -f "$SCRIPT_DIR/install.sh" ]; then
    echo "Missing installer startup script: $SCRIPT_DIR/install.sh" >&2
    exit 1
fi

if [ ! -f "$SCRIPT_DIR/setup" ]; then
    echo "Missing dependency setup script: $SCRIPT_DIR/setup" >&2
    exit 1
fi

WORK_DIR="$SCRIPT_DIR/.work"
PAYLOAD_DIR="$WORK_DIR/tupitube-desk-installer"
ROOT_DIR="$PAYLOAD_DIR/root"
EXTERNAL_LIB_DIR="$ROOT_DIR/lib/external"
BIN_DIR="$ROOT_DIR/bin"
QT_PLUGIN_DIR_DEFAULT=""
QT_PLUGIN_DIR=""
ARCHIVE_NAME="tupitube-desk-${VERSION}-linux-x64.run"
ARCHIVE_PATH="$OUTPUT_DIR/$ARCHIVE_NAME"
QUEUE_FILE="$WORK_DIR/.dep_queue"
SEEN_FILE="$WORK_DIR/.dep_seen"
COPY_SEEN_FILE="$WORK_DIR/.copy_seen"
MANIFEST_FILE="$PAYLOAD_DIR/external-libs.manifest"

if ! command -v ldd >/dev/null 2>&1; then
    echo "Missing required tool: ldd" >&2
    exit 1
fi

for path in "$QT_LIB_DEFAULT" "$FFMPEG_LIB_DEFAULT" "$QUAZIP_LIB_DEFAULT" "$LIBSNDFILE_LIB_DEFAULT"; do
    if [ ! -d "$path" ]; then
        echo "Dependency path does not exist: $path" >&2
        exit 1
    fi
done

rm -rf "$PAYLOAD_DIR"
mkdir -p "$ROOT_DIR" "$OUTPUT_DIR"

cp -a "$SOURCE_PREFIX"/. "$ROOT_DIR"/
mkdir -p "$EXTERNAL_LIB_DIR"
cp "$SCRIPT_DIR/install.sh" "$PAYLOAD_DIR/install.sh"
chmod +x "$PAYLOAD_DIR/install.sh"
cp "$SCRIPT_DIR/setup" "$PAYLOAD_DIR/setup"
chmod +x "$PAYLOAD_DIR/setup"

normalize_dir() {
    value="$1"
    while [ "${value%/}" != "$value" ]; do
        value="${value%/}"
    done
    printf '%s\n' "$value"
}

resolve_path() {
    value="$1"
    if command -v readlink >/dev/null 2>&1; then
        resolved=$(readlink -f "$value" 2>/dev/null || true)
        if [ -n "$resolved" ]; then
            printf '%s\n' "$resolved"
            return
        fi
    fi
    printf '%s\n' "$value"
}

QT_LIB_DEFAULT=$(normalize_dir "$QT_LIB_DEFAULT")
FFMPEG_LIB_DEFAULT=$(normalize_dir "$FFMPEG_LIB_DEFAULT")
QUAZIP_LIB_DEFAULT=$(normalize_dir "$QUAZIP_LIB_DEFAULT")
LIBSNDFILE_LIB_DEFAULT=$(normalize_dir "$LIBSNDFILE_LIB_DEFAULT")

QT_LIB_DEFAULT=$(resolve_path "$QT_LIB_DEFAULT")
FFMPEG_LIB_DEFAULT=$(resolve_path "$FFMPEG_LIB_DEFAULT")
QUAZIP_LIB_DEFAULT=$(resolve_path "$QUAZIP_LIB_DEFAULT")
LIBSNDFILE_LIB_DEFAULT=$(resolve_path "$LIBSNDFILE_LIB_DEFAULT")

if [ -d "$QT_LIB_DEFAULT/lib" ] && [ -d "$QT_LIB_DEFAULT/plugins" ]; then
    # --with-qt points to Qt root (e.g. .../gcc_64)
    QT_PLUGIN_DIR_DEFAULT="$QT_LIB_DEFAULT/plugins"
    QT_LIB_DEFAULT="$QT_LIB_DEFAULT/lib"
elif [ -d "$QT_LIB_DEFAULT" ] && [ -d "$(dirname "$QT_LIB_DEFAULT")/plugins" ]; then
    # --with-qt points directly to Qt lib directory
    QT_PLUGIN_DIR_DEFAULT="$(dirname "$QT_LIB_DEFAULT")/plugins"
else
    echo "Unable to resolve Qt plugins directory from --with-qt path: $QT_LIB_DEFAULT" >&2
    echo "Expected either a Qt root containing lib/ and plugins/, or a Qt lib directory with sibling plugins/." >&2
    exit 1
fi

QT_PLUGIN_DIR="$QT_PLUGIN_DIR_DEFAULT"

is_allowed_dep() {
    dep=$(resolve_path "$1")
    case "$dep" in
        "$QT_LIB_DEFAULT"/*|"$QT_LIB_DEFAULT") return 0 ;;
        "$FFMPEG_LIB_DEFAULT"/*|"$FFMPEG_LIB_DEFAULT") return 0 ;;
        "$QUAZIP_LIB_DEFAULT"/*|"$QUAZIP_LIB_DEFAULT") return 0 ;;
        "$LIBSNDFILE_LIB_DEFAULT"/*|"$LIBSNDFILE_LIB_DEFAULT") return 0 ;;
        *) return 1 ;;
    esac
}

extract_ldd_paths() {
    target="$1"
    ldd "$target" 2>/dev/null | awk '
        /=> \/.*/ { print $3 }
        /^\/[^[:space:]]+/ { print $1 }
    '
}

extract_needed_sonames() {
    target="$1"
    if command -v readelf >/dev/null 2>&1; then
        readelf -d "$target" 2>/dev/null | awk -F'[][]' '/NEEDED/ { print $2 }'
    fi
}

find_dep_by_soname() {
    soname="$1"
    for root in "$QT_LIB_DEFAULT" "$FFMPEG_LIB_DEFAULT" "$QUAZIP_LIB_DEFAULT" "$LIBSNDFILE_LIB_DEFAULT"; do
        candidate="$root/$soname"
        if [ -f "$candidate" ]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    return 1
}

copy_alias_symlinks() {
    dep="$1"
    resolved=$(resolve_path "$dep")
    dep_dir=$(dirname "$dep")
    dep_base=$(basename "$dep")
    dep_stem="${dep_base%%.so*}"

    for alias in "$dep_dir"/"$dep_stem".so*; do
        [ -L "$alias" ] || continue
        alias_resolved=$(resolve_path "$alias")
        if [ "$alias_resolved" = "$resolved" ]; then
            copy_external_lib "$alias"
        fi
    done
}

copy_external_lib() {
    original="$1"
    src=$(resolve_path "$original")
    base=$(basename "$original")
    dst="$EXTERNAL_LIB_DIR/$base"

    if [ -L "$original" ]; then
        key="symlink:$original"
        if grep -Fxq "$key" "$COPY_SEEN_FILE"; then
            return
        fi
        echo "$key" >> "$COPY_SEEN_FILE"

        link_target=$(readlink "$original")
        if [ -e "$dst" ]; then
            if [ ! -L "$dst" ] || [ "$(readlink "$dst")" != "$link_target" ]; then
                echo "Conflicting symlink dependency detected: $base" >&2
                echo "  Existing: $dst" >&2
                echo "  Incoming target: $link_target" >&2
                exit 1
            fi
        else
            ln -s "$link_target" "$dst"
            echo "$original -> $dst (symlink to $link_target)" >> "$MANIFEST_FILE"
        fi

        if [ "${link_target#/}" != "$link_target" ]; then
            next="$link_target"
        else
            next="$(dirname "$original")/$link_target"
        fi
        if [ -e "$next" ]; then
            copy_external_lib "$next"
        fi
        return
    fi

    key="file:$src"
    if grep -Fxq "$key" "$COPY_SEEN_FILE"; then
        return
    fi
    echo "$key" >> "$COPY_SEEN_FILE"

    if [ -e "$dst" ]; then
        if [ -L "$dst" ] || ! cmp -s "$src" "$dst"; then
            echo "Conflicting dependency filename detected: $base" >&2
            echo "  Existing: $dst" >&2
            echo "  Incoming: $src" >&2
            exit 1
        fi
        return
    fi

    cp -L "$src" "$dst"
    echo "$src -> $dst" >> "$MANIFEST_FILE"
}

: > "$QUEUE_FILE"
: > "$SEEN_FILE"
: > "$COPY_SEEN_FILE"
echo "# Bundled external dependencies" > "$MANIFEST_FILE"

copy_qt_plugin() {
    rel_path="$1"
    src="$QT_PLUGIN_DIR/$rel_path"
    dst="$BIN_DIR/$rel_path"

    if [ ! -f "$src" ]; then
        return
    fi

    mkdir -p "$(dirname "$dst")"
    cp -L "$src" "$dst"
    echo "$src -> $dst" >> "$MANIFEST_FILE"
}

copy_optional_external_libs() {
    pattern="$1"
    found="0"

    for candidate in $pattern; do
        [ -e "$candidate" ] || continue
        found="1"
        copy_external_lib "$candidate"
        copy_alias_symlinks "$candidate"
    done

    [ "$found" = "1" ] || true
}

copy_qt_plugin_required() {
    rel_path="$1"
    src="$QT_PLUGIN_DIR/$rel_path"
    dst="$BIN_DIR/$rel_path"

    if [ ! -f "$src" ]; then
        echo "Missing required Qt plugin: $src" >&2
        exit 1
    fi

    mkdir -p "$(dirname "$dst")"
    cp -L "$src" "$dst"
    echo "$src -> $dst" >> "$MANIFEST_FILE"
}

if [ -d "$QT_PLUGIN_DIR" ]; then
    # Requested runtime layout in bin/
    copy_qt_plugin_required "platforms/libqxcb.so"

    copy_qt_plugin_required "imageformats/libqsvg.so"
    copy_qt_plugin_required "imageformats/libqgif.so"
    copy_qt_plugin_required "imageformats/libqwbmp.so"
    copy_qt_plugin_required "imageformats/libqjpeg.so"
    copy_qt_plugin_required "imageformats/libqtga.so"
    copy_qt_plugin_required "imageformats/libqtiff.so"
    copy_qt_plugin_required "imageformats/libqwebp.so"
    copy_qt_plugin_required "imageformats/libqico.so"
    copy_qt_plugin_required "imageformats/libqicns.so"

    copy_qt_plugin_required "mediaservice/libgstmediaplayer.so"
    copy_qt_plugin_required "mediaservice/libgstmediacapture.so"
    copy_qt_plugin_required "mediaservice/libgstcamerabin.so"
    copy_qt_plugin_required "mediaservice/libgstaudiodecoder.so"
    copy_qt_plugin_required "mediaservice/libQDSLRCamera.so"

    # Optional: include Qt SQL drivers when available.
    copy_qt_plugin "sqldrivers/libqsqlite.so"
    copy_qt_plugin "sqldrivers/libqsqlmysql.so"
    copy_qt_plugin "sqldrivers/libqsqlpsql.so"
fi

# Always bundle QtSql runtime library if it exists in the configured Qt lib path.
copy_optional_external_libs "$QT_LIB_DEFAULT/libQt5Sql.so*"

find "$ROOT_DIR" -type f \( -perm -111 -o -name "*.so" -o -name "*.so.*" \) > "$QUEUE_FILE"

while [ -s "$QUEUE_FILE" ]; do
    current=$(sed -n '1p' "$QUEUE_FILE")
    tail -n +2 "$QUEUE_FILE" > "$QUEUE_FILE.tmp"
    mv "$QUEUE_FILE.tmp" "$QUEUE_FILE"

    if grep -Fxq "$current" "$SEEN_FILE"; then
        continue
    fi
    echo "$current" >> "$SEEN_FILE"

    deps=$(extract_ldd_paths "$current" || true)
    for dep in $deps; do
        [ -f "$dep" ] || continue
        if is_allowed_dep "$dep"; then
            copy_external_lib "$dep"
            copy_alias_symlinks "$dep"
            if ! grep -Fxq "$dep" "$SEEN_FILE" && ! grep -Fxq "$dep" "$QUEUE_FILE"; then
                echo "$dep" >> "$QUEUE_FILE"
            fi
        fi
    done

    sonames=$(extract_needed_sonames "$current" || true)
    for soname in $sonames; do
        dep=$(find_dep_by_soname "$soname" || true)
        [ -n "$dep" ] || continue
        if is_allowed_dep "$dep"; then
            copy_external_lib "$dep"
            copy_alias_symlinks "$dep"
            dep=$(resolve_path "$dep")
            if ! grep -Fxq "$dep" "$SEEN_FILE" && ! grep -Fxq "$dep" "$QUEUE_FILE"; then
                echo "$dep" >> "$QUEUE_FILE"
            fi
        fi
    done
done

rm -f "$QUEUE_FILE" "$SEEN_FILE" "$COPY_SEEN_FILE" "$QUEUE_FILE.tmp"

if ! grep -Fq "$QUAZIP_LIB_DEFAULT/" "$MANIFEST_FILE"; then
    for candidate in "$QUAZIP_LIB_DEFAULT"/libquazip*.so*; do
        [ -f "$candidate" ] || continue
        copy_external_lib "$candidate"
        copy_alias_symlinks "$candidate"
    done
fi

if [ ! -s "$MANIFEST_FILE" ] || [ "$(wc -l < "$MANIFEST_FILE")" -le 1 ]; then
    echo "No external dependencies were bundled. Verify dependency paths and source prefix." >&2
    exit 1
fi

cat > "$PAYLOAD_DIR/installer.defaults" <<EOF
TARGET_PREFIX_DEFAULT=$TARGET_PREFIX_DEFAULT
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
