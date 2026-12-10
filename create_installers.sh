#!/usr/bin/env bash
set -euo pipefail

usage() {
	cat <<EOF
Usage: $0 [--client-only|--server-only] [--jobs N] [--skip-client-setup]

Automate local test deployment for TupiTube Desk (client) and TupiTube Server:
1) build from source
2) install to local prefixes
3) create makeself installers
4) reinstall from the generated .run installers

Options:
  --client-only         Deploy only Desk
  --server-only         Deploy only Server
  --jobs N              Parallel jobs for make (default: detected CPU count)
	--skip-client-setup   Skip Desk installer dependency setup routine
												(forwarded as --skip-deps to makeself install.sh)
  --help                Show this help

Environment overrides:
  TUPI_ROOT             Default: /home/xtingray/tupitube
  DESK_PREFIX           Default: /usr/local/tupitube.desk
  SERVER_PREFIX         Default: /usr/local/tupitube.server
  DESK_VERSION          Default: 0.2.24
  SERVER_VERSION        Default: 1.0.0
	SERVER_EXTERNAL_LIB   Default: /usr/local/tupitube.desk/lib/external
	QUAZIP_ROOT           Default: /usr/local/quazip
	FFMPEG_ROOT           Default: /usr/local/ffmpeg
	LIBSNDFILE_ROOT       Default: /usr/local/libsndfile
	SERVER_QT_LIB         Default: /home/xtingray/Qt5/5.15.2/gcc_64/lib
  QT_PATH               Default: /home/xtingray/Qt5/5.15.2/gcc_64
  FFMPEG_LIB            Default: /usr/local/ffmpeg/lib
  QUAZIP_LIB            Default: /usr/local/quazip/lib
  LIBSNDFILE_LIB        Default: /usr/local/libsndfile/lib
EOF
}

log() {
	echo "[$(date +%H:%M:%S)] $*"
}

require_dir() {
	local path="$1"
	if [ ! -d "$path" ]; then
		echo "Missing directory: $path" >&2
		exit 1
	fi
}

require_file() {
	local path="$1"
	if [ ! -f "$path" ]; then
		echo "Missing file: $path" >&2
		exit 1
	fi
}

cpu_count() {
	if command -v nproc >/dev/null 2>&1; then
		nproc
		return
	fi
	getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2
}

TARGET="both"
JOBS="$(cpu_count)"
SKIP_CLIENT_SETUP="0"

while [ $# -gt 0 ]; do
	case "$1" in
		--client-only)
			TARGET="client"
			shift
			;;
		--server-only)
			TARGET="server"
			shift
			;;
		--jobs)
			JOBS="$2"
			shift 2
			;;
		--jobs=*)
			JOBS="${1#*=}"
			shift
			;;
		--skip-client-setup)
			SKIP_CLIENT_SETUP="1"
			shift
			;;
		--help|-h)
			usage
			exit 0
			;;
		*)
			echo "Unknown option: $1" >&2
			usage
			exit 1
			;;
	esac
done

TUPI_ROOT="${TUPI_ROOT:-/home/xtingray/tupitube}"
DESK_PREFIX="${DESK_PREFIX:-/usr/local/tupitube.desk}"
SERVER_PREFIX="${SERVER_PREFIX:-/usr/local/tupitube.server}"
DESK_VERSION="${DESK_VERSION:-0.2.24}"
SERVER_VERSION="${SERVER_VERSION:-1.0.0}"
QT_PATH="${QT_PATH:-/home/xtingray/Qt5/5.15.2/gcc_64}"
FFMPEG_LIB="${FFMPEG_LIB:-/usr/local/ffmpeg/lib}"
QUAZIP_LIB="${QUAZIP_LIB:-/usr/local/quazip/lib}"
LIBSNDFILE_LIB="${LIBSNDFILE_LIB:-/usr/local/libsndfile/lib}"
QUAZIP_ROOT="${QUAZIP_ROOT:-/usr/local/quazip}"
FFMPEG_ROOT="${FFMPEG_ROOT:-/usr/local/ffmpeg}"
LIBSNDFILE_ROOT="${LIBSNDFILE_ROOT:-/usr/local/libsndfile}"
SERVER_EXTERNAL_LIB="${SERVER_EXTERNAL_LIB:-$DESK_PREFIX/lib/external}"
SERVER_QT_LIB="${SERVER_QT_LIB:-/home/xtingray/Qt5/5.15.2/gcc_64/lib}"

DESK_SRC="$TUPI_ROOT/sources/tupitube.desk"
SERVER_SRC="$TUPI_ROOT/sources/tupitube.server"
CLIENT_MAKESELF_DIR="$TUPI_ROOT/makeself/client"
SERVER_MAKESELF_DIR="$TUPI_ROOT/makeself/server"

DESK_RUN="$CLIENT_MAKESELF_DIR/dist/tupitube-desk-${DESK_VERSION}-linux-x64.run"
SERVER_RUN="$SERVER_MAKESELF_DIR/dist/tupitube-server-${SERVER_VERSION}-linux-x64.run"

require_dir "$DESK_SRC"
require_dir "$SERVER_SRC"
require_dir "$CLIENT_MAKESELF_DIR"
require_dir "$SERVER_MAKESELF_DIR"
require_dir "$FFMPEG_LIB"
require_dir "$QUAZIP_LIB"
require_dir "$LIBSNDFILE_LIB"
require_dir "$QUAZIP_ROOT"
require_dir "$FFMPEG_ROOT"
require_dir "$LIBSNDFILE_ROOT"

if [ -d "$QT_PATH/lib" ] && [ -d "$QT_PATH/plugins" ]; then
	QT_LIB_ARG="$QT_PATH"
elif [ -d "$QT_PATH" ]; then
	QT_LIB_ARG="$QT_PATH"
else
	echo "Invalid QT_PATH: $QT_PATH" >&2
	exit 1
fi

require_file "$DESK_SRC/configure"
require_file "$SERVER_SRC/configure"
require_file "$CLIENT_MAKESELF_DIR/build-installer.sh"
require_file "$SERVER_MAKESELF_DIR/build-installer.sh"

if [ "$(id -u)" -ne 0 ]; then
	log "Refreshing sudo credentials"
	sudo -v
fi

deploy_client() {
	log "Desk: configuring and building from source"
	cd "$DESK_SRC"
	sudo rm -rf "$DESK_PREFIX"
	./configure \
		--prefix="$DESK_PREFIX" \
		--with-quazip="$QUAZIP_ROOT" \
		--with-ffmpeg="$FFMPEG_ROOT" \
		--with-libsndfile="$LIBSNDFILE_ROOT" \
		--install-headers
	make -j"$JOBS"

	log "Desk: installing source build"
	sudo make install

	log "Desk: rebuilding makeself installer"
	cd "$CLIENT_MAKESELF_DIR"
	rm -f "$DESK_RUN"
	./build-installer.sh \
		--source-prefix "$DESK_PREFIX" \
		--version "$DESK_VERSION" \
		--with-qt "$QT_LIB_ARG" \
		--with-ffmpeg "$FFMPEG_LIB" \
		--with-quazip "$QUAZIP_LIB" \
		--with-libsndfile "$LIBSNDFILE_LIB"

	require_file "$DESK_RUN"

	log "Desk: reinstalling from generated installer"
	sudo rm -rf "$DESK_PREFIX"
	if [ "$SKIP_CLIENT_SETUP" = "1" ]; then
		log "Desk: setup routine disabled (using --skip-deps)"
		sudo sh "$DESK_RUN" -- --prefix "$DESK_PREFIX" --skip-deps
	else
		sudo sh "$DESK_RUN" -- --prefix "$DESK_PREFIX"
	fi
}

deploy_server() {
	log "Server: configuring and building from source"
	cd "$SERVER_SRC"
	sudo rm -rf "$SERVER_PREFIX"
	require_dir "$SERVER_EXTERNAL_LIB"

	# Server build must link against the dependency bundle installed by Desk.
	local server_qt_lib="$SERVER_QT_LIB"
	if [ -f "$SERVER_EXTERNAL_LIB/libQt5Core.so" ]; then
		server_qt_lib="$SERVER_EXTERNAL_LIB"
	fi

	./configure \
		--prefix="$SERVER_PREFIX" \
		--with-tupitube="$DESK_PREFIX" \
		--with-debug \
		--with-qt="$server_qt_lib" \
		--with-quazip="$SERVER_EXTERNAL_LIB" \
		--with-ffmpeg="$SERVER_EXTERNAL_LIB"
	make -j"$JOBS"

	log "Server: installing source build"
	sudo make install

	log "Server: rebuilding makeself installer"
	cd "$SERVER_MAKESELF_DIR"
	rm -f "$SERVER_RUN"
	./build-installer.sh \
		--source-prefix "$DESK_PREFIX" \
		--server-prefix "$SERVER_PREFIX" \
		--version "$SERVER_VERSION"

	require_file "$SERVER_RUN"

	log "Server: reinstalling from generated installer"
	sudo rm -rf "$SERVER_PREFIX"
	sudo sh "$SERVER_RUN" -- --prefix "$SERVER_PREFIX" --with-tupitube "$DESK_PREFIX"
}

log "Starting deployment pipeline (target=$TARGET, jobs=$JOBS)"

if [ "$TARGET" = "both" ] || [ "$TARGET" = "client" ]; then
	deploy_client
fi

if [ "$TARGET" = "both" ] || [ "$TARGET" = "server" ]; then
	deploy_server
fi

log "Deployment pipeline finished successfully"
