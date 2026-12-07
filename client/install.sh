#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
DEFAULTS_FILE="$SCRIPT_DIR/installer.defaults"
INSTALL_BASE_DIR="${USER_PWD:-$PWD}"

TARGET_PREFIX_DEFAULT=""

if [ -f "$DEFAULTS_FILE" ]; then
    # shellcheck disable=SC1090
    . "$DEFAULTS_FILE"
fi

if [ -z "$TARGET_PREFIX_DEFAULT" ]; then
    TARGET_PREFIX_DEFAULT="$INSTALL_BASE_DIR/tupitube.desk"
fi

PREFIX="$TARGET_PREFIX_DEFAULT"
FORCE="0"

usage() {
    cat <<EOF
Usage: ./tupitube-desk-*.run -- [options]

Installer options:
  --prefix PATH            Installation prefix (default: $TARGET_PREFIX_DEFAULT)
  --force                  Overwrite destination files
  --help                   Show this help

Example:
    ./tupitube-desk-0.2.24-linux-x64.run -- \
        --prefix "$INSTALL_BASE_DIR/tupitube.desk"
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --prefix)
            PREFIX="$2"; shift 2 ;;
        --prefix=*)
            PREFIX="${1#*=}"; shift ;;
        --force)
            FORCE="1"; shift ;;
        --help|-h)
            usage; exit 0 ;;
        *)
            echo "Unknown installer option: $1" >&2
            usage
            exit 1 ;;
    esac
done

case "$PREFIX" in
    /*)
        ;;
    *)
        PREFIX="$INSTALL_BASE_DIR/$PREFIX"
        ;;
esac

if [ ! -d "$SCRIPT_DIR/root" ]; then
    echo "Invalid payload: missing root directory" >&2
    exit 1
fi

if [ "$FORCE" = "0" ] && [ -e "$PREFIX" ] && [ "$(ls -A "$PREFIX" 2>/dev/null || true)" != "" ]; then
    echo "Destination is not empty: $PREFIX" >&2
    echo "Use --force to continue." >&2
    exit 1
fi

mkdir -p "$PREFIX"
cp -a "$SCRIPT_DIR/root"/. "$PREFIX"/

mkdir -p "$PREFIX/bin"
LAUNCHER="$PREFIX/bin/tupitube.desk"

cat > "$LAUNCHER" <<EOF
#!/bin/bash

export TUPITUBE_HOME="$PREFIX"
export TUPITUBE_SHARE="$PREFIX/share/tupitube"
export TUPITUBE_LIB="$PREFIX/lib/tupitube:$PREFIX/lib/tupitube/raster"
export TUPITUBE_PLUGIN="$PREFIX/lib/tupitube/plugins"
export TUPITUBE_BIN="$PREFIX/lib/tupitube"
export TUPITUBE_EXTERNAL_LIB="$PREFIX/lib/external"
export QT_PLUGIN_PATH="$PREFIX/plugins"
export QT_QPA_PLATFORM_PLUGIN_PATH="$PREFIX/plugins/platforms"

export LD_LIBRARY_PATH="\${TUPITUBE_EXTERNAL_LIB}:\${TUPITUBE_LIB}:\${TUPITUBE_PLUGIN}:\$LD_LIBRARY_PATH"

exec \${TUPITUBE_BIN}/tupitube.bin "\$@"
EOF

chmod 0755 "$LAUNCHER"

echo "Installed TupiTube Desk into: $PREFIX"
echo "Launcher: $LAUNCHER"
