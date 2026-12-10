#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
DEFAULTS_FILE="$SCRIPT_DIR/installer.defaults"
INSTALL_BASE_DIR="${USER_PWD:-$PWD}"

TARGET_PREFIX_DEFAULT=""
DESK_PREFIX_DEFAULT="/usr/local/tupitube.desk"

if [ -f "$DEFAULTS_FILE" ]; then
    # shellcheck disable=SC1090
    . "$DEFAULTS_FILE"
fi

if [ -z "$TARGET_PREFIX_DEFAULT" ]; then
    TARGET_PREFIX_DEFAULT="$INSTALL_BASE_DIR/tupitube.server"
fi

PREFIX="$TARGET_PREFIX_DEFAULT"
TUPITUBE_HOME="$DESK_PREFIX_DEFAULT"
FORCE="0"

usage() {
    cat <<EOF
Usage: ./tupitube-server-*.run -- [options]

Installer options:
  --prefix PATH            Installation prefix (default: $TARGET_PREFIX_DEFAULT)
    --with-tupitube PATH     TUPITUBE_HOME path (default: $DESK_PREFIX_DEFAULT)
  --force                  Overwrite destination files
  --help                   Show this help

Example:
    ./tupitube-server-0.2.24-linux-x64.run -- \
        --prefix "$INSTALL_BASE_DIR/tupitube.server" \
    --with-tupitube /usr/local/tupitube.desk
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --prefix)
            PREFIX="$2"; shift 2 ;;
        --prefix=*)
            PREFIX="${1#*=}"; shift ;;
        --with-tupitube)
            TUPITUBE_HOME="$2"; shift 2 ;;
        --with-tupitube=*)
            TUPITUBE_HOME="${1#*=}"; shift ;;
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

if [ -z "$TUPITUBE_HOME" ]; then
    TUPITUBE_HOME="$(dirname "$PREFIX")/tupitube.desk"
fi

HAS_BUNDLED_EXTERNAL="0"
if [ -d "$SCRIPT_DIR/root/lib/external" ] && [ "$(ls -A "$SCRIPT_DIR/root/lib/external" 2>/dev/null || true)" != "" ]; then
    HAS_BUNDLED_EXTERNAL="1"
fi

if [ ! -d "$TUPITUBE_HOME/lib/external" ]; then
    sibling_desk="$(dirname "$PREFIX")/tupitube.desk"
    if [ -d "$sibling_desk/lib/external" ]; then
        TUPITUBE_HOME="$sibling_desk"
    fi
fi

if [ "$HAS_BUNDLED_EXTERNAL" != "1" ] && [ ! -d "$TUPITUBE_HOME/lib/external" ]; then
    echo "Missing required dependency path: $TUPITUBE_HOME/lib/external" >&2
    echo "Install TupiTube Desk with bundled dependencies first, or pass --with-tupitube <desk path>." >&2
    exit 1
fi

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
LAUNCHER="$PREFIX/bin/tupitube.server"

cat > "$LAUNCHER" <<EOF
#!/bin/bash

export TUPITUBE_HOME="$TUPITUBE_HOME"
export TUPITUBE_EXTERNAL_LIB="$TUPITUBE_HOME/lib/external"
export TUPITUBE_LIB="$TUPITUBE_HOME/lib/tupitube"
export TUPITUBE_PLUGIN="$TUPITUBE_HOME/lib/tupitube/plugins"
export SERVER_LIB="$PREFIX/lib"
export SERVER_EXTERNAL_LIB="$PREFIX/lib/external"
export QT_PLUGIN_PATH="$PREFIX/bin:$TUPITUBE_HOME/plugins"
export QT_QPA_PLATFORM_PLUGIN_PATH="$TUPITUBE_HOME/plugins/platforms"
export LD_LIBRARY_PATH="\${SERVER_EXTERNAL_LIB}:\${TUPITUBE_EXTERNAL_LIB}:\${TUPITUBE_LIB}:\${TUPITUBE_PLUGIN}:\${SERVER_LIB}:\${LD_LIBRARY_PATH:-}"
export QT_NO_GLIB="1"
EOF

cat >> "$LAUNCHER" <<'EOF'
BASE=`dirname "$0"`

exec ${BASE}/tupitube.server.bin
EOF

chmod 0755 "$LAUNCHER"

echo "Installed TupiTube Server into: $PREFIX"
echo "Launcher: $LAUNCHER"
