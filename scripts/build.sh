#!/bin/sh
# Container build, the same one CI uses. Only needs Docker.
#   scripts/build.sh test        vet, gofmt and tests
#   scripts/build.sh image       runtime image for this machine (flume_exporter:dev)
#   scripts/build.sh binaries    every release binary into ./out
set -eu
cd "$(dirname "$0")/.."

export DOCKER_BUILDKIT=1
VERSION="${VERSION:-dev}"
COMMIT="${COMMIT:-$(git rev-parse --short HEAD 2>/dev/null || echo unknown)}"
BUILD_DATE="${BUILD_DATE:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"
ARGS="--build-arg VERSION=$VERSION --build-arg COMMIT=$COMMIT --build-arg BUILD_DATE=$BUILD_DATE"

case "${1:-}" in
test)
	echo "running gofmt, go vet and go test ..."
	docker build --progress=quiet --target test . >/dev/null
	echo "tests passed"
	;;
image)
	# shellcheck disable=SC2086
	echo "building image ..."
	docker build --progress=quiet $ARGS -t "flume_exporter:$VERSION" . >/dev/null
	echo "built image flume_exporter:$VERSION"
	echo "run it with:"
	echo "  docker run --rm -p 127.0.0.1:9193:9193 --env-file .env -v flume_tokens:/data flume_exporter:$VERSION"
	echo "(copy config.example to .env and fill in your Flume credentials first)"
	;;
binaries)
	rm -rf out && mkdir out
	for p in linux/amd64 linux/arm64 linux/arm/v7 windows/amd64; do
		name="flume_exporter-$(echo "$p" | sed 's|arm/v7|armv7|; s|/|-|')"
		ext=""; [ "${p%%/*}" = windows ] && ext=".exe"
		tmp="$(mktemp -d)"
		# shellcheck disable=SC2086
		echo "building $p ..."
		docker build --progress=quiet $ARGS --target binaries --platform "$p" --output "$tmp" . >/dev/null
		mv "$tmp/flume_exporter" "out/$name$ext"
		rmdir "$tmp"
	done
	echo
	echo "Built $VERSION ($COMMIT) into $(pwd)/out:"
	for f in out/*; do
		printf '  %s  (%s)\n' "$(pwd)/$f" "$(du -h "$f" | cut -f1 | tr -d ' ')"
	done
	;;
*)
	echo "usage: $0 test|image|binaries" >&2
	exit 2
	;;
esac
