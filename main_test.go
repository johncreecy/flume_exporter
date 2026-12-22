package main

import (
	"encoding/json"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestCalculateOptimalScrapeInterval(t *testing.T) {
	c := NewConfig()
	tests := []struct {
		devices int
		want    time.Duration
	}{
		{0, 2 * time.Minute},   // floor
		{1, 2 * time.Minute},   // 60s * 2
		{3, 4 * time.Minute},   // 60s * 4
		{9, 10 * time.Minute},  // 60s * 10
		{50, 10 * time.Minute}, // ceiling
	}
	for _, tt := range tests {
		if got := c.calculateOptimalScrapeInterval(tt.devices); got != tt.want {
			t.Errorf("devices=%d: got %v, want %v", tt.devices, got, tt.want)
		}
	}
}

func TestCalculateOptimalScrapeIntervalFollowsAPIMinInterval(t *testing.T) {
	c := NewConfig()
	c.APIMinInterval = 30 * time.Second
	if got := c.calculateOptimalScrapeInterval(9); got != 5*time.Minute {
		t.Errorf("got %v, want 5m", got)
	}
}

func TestGetScrapeIntervalHonorsCustomValue(t *testing.T) {
	c := NewConfig()
	c.ScrapeInterval = 45 * time.Second
	if got := c.GetScrapeInterval(10); got != 45*time.Second {
		t.Errorf("got %v, want 45s", got)
	}
}

func TestGetScrapeIntervalHonorsThirtySeconds(t *testing.T) {
	c := NewConfig()
	c.ScrapeInterval = 30 * time.Second
	if got := c.GetScrapeInterval(1); got != 30*time.Second {
		t.Errorf("got %v, want 30s", got)
	}
}

func TestGetScrapeIntervalIsAutomaticByDefault(t *testing.T) {
	c := NewConfig()
	if got := c.GetScrapeInterval(3); got != 4*time.Minute {
		t.Errorf("got %v, want 4m", got)
	}
	c.ScrapeInterval = -time.Second
	if got := c.GetScrapeInterval(3); got != 4*time.Minute {
		t.Errorf("negative interval: got %v, want 4m", got)
	}
}

func TestDefaultAPIMinIntervalIsOneMinute(t *testing.T) {
	if got := NewConfig().APIMinInterval; got != time.Minute {
		t.Errorf("got %v, want 1m", got)
	}
}

func TestShouldProcessDevice(t *testing.T) {
	e := &FlumeExporter{config: &Config{}}
	if !e.shouldProcessDevice("123") {
		t.Error("no filter should process every device")
	}
	e.config.DeviceIDs = "123, 456"
	for id, want := range map[string]bool{"123": true, "456": true, "789": false, "": false} {
		if got := e.shouldProcessDevice(id); got != want {
			t.Errorf("shouldProcessDevice(%q) = %v, want %v", id, got, want)
		}
	}
}

func TestRateLimiterSpacesCalls(t *testing.T) {
	rl := NewRateLimiter(30 * time.Millisecond)
	rl.Wait()
	start := time.Now()
	rl.Wait()
	if elapsed := time.Since(start); elapsed < 25*time.Millisecond {
		t.Errorf("second Wait returned after %v, want >= ~30ms", elapsed)
	}
}

func TestAuthenticationStatusDoesNotLeakTokens(t *testing.T) {
	c := &FlumeClient{
		accessToken:  "ACCESS-TOKEN-SECRET-VALUE",
		refreshToken: "REFRESH-TOKEN-SECRET-VALUE",
		tokenExpiry:  time.Now().Add(time.Hour),
	}
	out, err := json.Marshal(c.GetAuthenticationStatus())
	if err != nil {
		t.Fatal(err)
	}
	for _, secret := range []string{"ACCESS-TOKEN", "REFRESH-TOKEN"} {
		if strings.Contains(string(out), secret) {
			t.Errorf("status output contains %q: %s", secret, out)
		}
	}
}

func TestDefaultTokenFileUsesStateDirectory(t *testing.T) {
	t.Setenv("STATE_DIRECTORY", "/var/lib/flume-exporter")
	want := filepath.Join("/var/lib/flume-exporter", "tokens.json")
	if got := defaultTokenFile(); got != want {
		t.Errorf("got %q, want %q", got, want)
	}
}

func TestShortID(t *testing.T) {
	if got := shortID("7066603621337058035"); got != "…8035" {
		t.Errorf("shortID = %q", got)
	}
	if got := shortID("abc"); got != "abc" {
		t.Errorf("shortID(short) = %q", got)
	}
}
