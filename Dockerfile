# syntax=docker/dockerfile:1
# Everything (tests, binaries, image) builds in containers, so Docker is the only tool needed.
#   docker build --target test .                       vet, gofmt and tests
#   docker build --target binaries --output out .      binary for this machine's platform
#   docker build -t flume_exporter .                   runtime image

# Go and distroless are pinned by tag and digest; Dependabot (.github/dependabot.yml) bumps both.
# runs on the build machine's own architecture and cross-compiles, so no emulation is needed
FROM --platform=$BUILDPLATFORM golang:1.26.12@sha256:5f240956f965ebed294243ca174e775f8357e25d3a7bce8923d69c0909b08f7f AS base
WORKDIR /src
COPY go.mod go.sum ./
RUN --mount=type=cache,target=/go/pkg/mod go mod download
COPY . .

FROM base AS test
RUN --mount=type=cache,target=/go/pkg/mod --mount=type=cache,target=/root/.cache/go-build \
    test -z "$(gofmt -l .)" || { echo "gofmt needed on:"; gofmt -l .; exit 1; } && \
    go vet ./... && go test ./... && \
    go mod verify && \
    go run golang.org/x/vuln/cmd/govulncheck@v1.11.0 ./...

FROM base AS build
ARG TARGETOS
ARG TARGETARCH
ARG TARGETVARIANT
ARG VERSION=dev
ARG COMMIT=unknown
ARG BUILD_DATE=unknown
# the version package feeds the flume_exporter_build_info metric
RUN --mount=type=cache,target=/go/pkg/mod --mount=type=cache,target=/root/.cache/go-build \
    GOARM="${TARGETVARIANT#v}" CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH \
    go build -trimpath -ldflags "-s -w \
      -X github.com/prometheus/common/version.Version=${VERSION} \
      -X github.com/prometheus/common/version.Revision=${COMMIT} \
      -X github.com/prometheus/common/version.BuildDate=${BUILD_DATE}" \
    -o /out/flume_exporter . && \
    mkdir -p /data

# only the binary, for --output
FROM scratch AS binaries
COPY --from=build /out/ /

FROM gcr.io/distroless/static:nonroot@sha256:8ce6dd87e9823c5b48dcfb2c8604714ccb351ce59607327bcc4957448da279b5
COPY --from=build /out/flume_exporter /flume_exporter
# the OAuth token cache lives here; mount a volume on /data to keep it across container restarts
COPY --from=build --chown=65532:65532 /data /data
ENV TOKEN_FILE=/data/tokens.json
EXPOSE 9193
ENTRYPOINT ["/flume_exporter"]
