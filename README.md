# Flume Water Prometheus Exporter

A Prometheus exporter for [Flume](https://flumewater.com/) water monitoring devices. It reads your own account data from the Flume API and exposes it as Prometheus metrics.

This is a personal project that I work on occasionally. Updates, fixes and replies may be slow or may not happen.

> This project is not affiliated with Flume, Inc. It is an unofficial client for the Flume Personal API. Make sure your use complies with [Flume's API terms](https://flumetech.readme.io/reference/introduction).

![Grafana dashboard showing flow rate, estimated hourly usage and 30 days of daily water usage](docs/dashboard-flume.png)

The screenshot is the included [Grafana dashboard](#grafana-dashboard).

## Features

- Current flow rate, per-period usage and daily totals per device
- Multi-device support with device name and location labels
- Optional filtering by device ID
- Token caching, with refresh before expiry, to keep API calls low
- Built-in rate limiting: one Flume API request per minute by default, well under Flume's limit (about 120 requests/hour)
- Exporter health metrics, including a rate-limit error counter
- A ready-made [Grafana dashboard](#grafana-dashboard)
- Docker image and prebuilt binaries for Linux (amd64, arm64, armv7) and Windows

## Requirements

- A Flume account with an API client (Flume portal: Settings, then Generate API Client). You need the client ID, client secret, and your account email and password.
- Go 1.26 or later to build.

## Build

```bash
git clone https://github.com/johncreecy/flume_exporter.git
cd flume_exporter
go build -o flume_exporter
```

Cross-compile for a Raspberry Pi with `GOOS=linux GOARCH=arm64 go build -o flume_exporter` (use `GOARCH=arm` for 32-bit).

### Container build (only Docker needed)

Tests and builds run inside containers, so no Go toolchain is required:

```bash
scripts/build.sh test       # gofmt, go vet, go test
scripts/build.sh binaries   # linux amd64/arm64/armv7 and windows amd64 into ./out
scripts/build.sh image      # runtime image for this machine
```

### Docker

Copy `config.example` to `.env`, fill in your Flume credentials, then run the published image from Docker Hub. The same image is on `ghcr.io/johncreecy/flume_exporter`.

```bash
docker run -d --name flume_exporter --restart unless-stopped \
  -p 127.0.0.1:9193:9193 --env-file .env -v flume_tokens:/data \
  johncreecy/flume_exporter:latest
```

To run an image you built yourself with `scripts/build.sh image`, use `flume_exporter:dev` instead.

The `/data` volume keeps the cached login token across restarts, which saves API calls.

`127.0.0.1:` publishes the port on this machine only. If Prometheus runs on another host, publish on that machine's LAN address instead (for example `-p 192.168.1.10:9193:9193`). See [Securing the endpoint](#securing-the-endpoint).

## Configuration

Settings come from environment variables or flags, and environment variables win if both are set. The client secret and password can only be set through the environment.

| Env var | Flag | Default | Description |
|---------|------|---------|-------------|
| `FLUME_CLIENT_ID` | `-client-id` | required | Flume API client ID |
| `FLUME_CLIENT_SECRET` | none (env only) | required | Flume API client secret |
| `FLUME_USERNAME` | `-username` | required | Flume account email |
| `FLUME_PASSWORD` | none (env only) | required | Flume account password |
| `LISTEN_ADDRESS` | `-listen-address` | `:9193` | Address to listen on |
| `METRICS_PATH` | `-metrics-path` | `/metrics` | Metrics path |
| `DEVICE_IDS` | `-device-ids` | all devices | Comma-separated device IDs to collect |
| `SCRAPE_INTERVAL` | `-scrape-interval` | automatic | Interval between API collections (see below) |
| `API_MIN_INTERVAL` | `-api-min-interval` | `1m` | Minimum time between Flume API requests |
| `TIMEOUT` | `-timeout` | `10s` | HTTP request timeout |
| `BASE_URL` | `-base-url` | `https://api.flumewater.com` | Flume API base URL |
| `TOKEN_FILE` | `-token-file` | see below | Where OAuth tokens are cached |

Credentials are never accepted as command-line flags, because arguments are visible to other users in the process list. Use environment variables or an environment file. Never commit your credentials; `config.example` is a template, and `.env` is git-ignored.

**Token cache:** tokens are cached (file mode `0600`) so restarts don't re-authenticate. The default location is `$STATE_DIRECTORY/tokens.json` when run under systemd, otherwise your user cache directory. Run with `-clear-tokens` to delete the cached tokens.

**Scrape interval:** the exporter asks the Flume API on its own timer, not when Prometheus scrapes it, so how often Prometheus scrapes makes no difference to the number of API requests. Unless you set `SCRAPE_INTERVAL`, it picks an interval from your device count, `API_MIN_INTERVAL` times (1 + devices), between 2 and 10 minutes. One device is polled every 2 minutes.

## Run

```bash
export FLUME_CLIENT_ID=...
export FLUME_CLIENT_SECRET=...
export FLUME_USERNAME=you@example.com
export FLUME_PASSWORD=...
./flume_exporter
```

Then open `http://localhost:9193/metrics`.

### Securing the endpoint

The exporter has no authentication or TLS, and its metrics show when water is used (so, roughly, when you are home). By default it listens on every network interface. Limit that:

- Set `LISTEN_ADDRESS=127.0.0.1:9193` if Prometheus runs on the same machine, or your LAN address (for example `192.168.1.10:9193`) if not.
- Or leave the default and firewall port 9193 to your Prometheus host.
- Never expose the port to the internet. For access across networks, use a VPN or a reverse proxy that adds authentication.

### systemd

```bash
sudo install -m 0755 flume_exporter /usr/local/bin/flume_exporter
sudo install -d -m 0750 /etc/flume_exporter
sudo cp config.example /etc/flume_exporter/config.env
sudo chmod 600 /etc/flume_exporter/config.env
sudoedit /etc/flume_exporter/config.env        # fill in your credentials
sudo cp flume-exporter.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now flume-exporter
journalctl -u flume-exporter -f
```

The unit runs as a transient unprivileged user and caches tokens under `/var/lib/flume_exporter`.

## Prometheus

```yaml
scrape_configs:
  - job_name: flume
    scrape_interval: 60s
    static_configs:
      - targets: ['localhost:9193']
```

The exporter collects from the Flume API on its own schedule, so Prometheus scraping more often does not cause extra API calls.

## Grafana dashboard

Import [`grafana/flume-water.json`](grafana/flume-water.json) with **Dashboards → New → Import → Upload JSON file**, then pick your Prometheus datasource.

Tested on Grafana 12.2.1 and 13.4.1. Older versions may work but are untested.

- **Overview (one screen):** flow right now, water used today, average per day, a 24-hour estimate, a leak check and the Flume API status, then the flow-rate graph, estimated hourly usage, the last 30 days as a bar chart, and your devices.
- **Collapsible sections:** usage history, flow detail and exporter health.

Things worth knowing:

- Flume's daily totals are refreshed only at startup, around 6 AM, around 6 PM and on a new day (to stay under the API limit), so **Used today** lags during the day. **Last 24h (estimate)** and **Estimated usage per hour** are calculated from the flow-rate samples instead, so they are rough figures.
- **Leak check** shows the lowest flow rate in the last 2 hours. It should read 0 (water was off at least once). A value above 0 means water has been running non-stop for 2 hours.

## Metrics

| Metric | Type | Labels | Description |
|--------|------|--------|-------------|
| `flume_current_flow_rate_gallons_per_minute` | Gauge | `device_id`, `device_name`, `location` | Current flow rate |
| `flume_daily_total_water_usage_gallons` | Gauge | `device_id`, `device_name`, `location`, `date` | Daily total (collected at startup, around 6 AM, around 6 PM, and on a new day) |
| `flume_device_info` | Gauge | `device_id`, `device_name`, `location`, `device_type` | Always 1 |
| `flume_exporter_scrape_duration_seconds` | Gauge | `endpoint` | Time spent on the last API call |
| `flume_exporter_scrape_success` | Gauge | `endpoint` | 1 if the last call succeeded |
| `flume_exporter_last_scrape_timestamp_seconds` | Gauge | `endpoint` | Unix time of the last call |
| `flume_exporter_rate_limit_errors_total` | Counter | `endpoint` | Rate-limit (HTTP 429) responses from Flume |
| `flume_exporter_build_info` | Gauge | `version`, `revision`, `goversion` | Version of the exporter, always 1 |

Example alert for rate-limit trouble:

```
increase(flume_exporter_rate_limit_errors_total[1h]) > 0
```

## Health endpoints

- `/health` reports token status without calling the API unless a login is needed.
- `/health/detailed` also validates the token against the API (this uses one API request, so don't poll it aggressively).

Neither endpoint is authenticated. Bind to localhost or put the exporter behind a firewall or reverse proxy if it is reachable by untrusted hosts.

## Device types

- **Bridge (type 1):** network gateways, metadata only.
- **Sensor (type 2):** water flow sensors, full metrics.

Find your device IDs from the `device_id` label in the metrics, or from the exporter's startup logs.

## Development

```bash
go vet ./...
go test ./...
```

## License

MIT. See [LICENSE](LICENSE).
