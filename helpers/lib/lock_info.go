// Small, read-only lockscreen labels without Python or a hyprctl subprocess.
package main

import (
	"encoding/json"
	"fmt"
	"io"
	"net"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"time"
)

func capsState(data []byte) (bool, bool) {
	var devices struct {
		Keyboards []struct {
			Main bool `json:"main"`
			Caps bool `json:"capsLock"`
		} `json:"keyboards"`
	}
	if json.Unmarshal(data, &devices) != nil {
		return false, false
	}
	for _, keyboard := range devices.Keyboards {
		if keyboard.Main {
			return keyboard.Caps, true
		}
	}
	return false, false
}

func caps(runtime, instance string) (bool, bool) {
	if instance == "" || strings.ContainsAny(instance, "/\\") {
		return false, false
	}
	path := filepath.Join(runtime, "hypr", instance, ".socket.sock")
	connection, err := net.DialTimeout("unix", path, 150*time.Millisecond)
	if err != nil {
		return false, false
	}
	defer connection.Close()
	if connection.SetDeadline(time.Now().Add(150*time.Millisecond)) != nil {
		return false, false
	}
	if _, err = io.WriteString(connection, "j/devices"); err != nil {
		return false, false
	}
	data, err := io.ReadAll(io.LimitReader(connection, 1024*1024))
	if err != nil {
		return false, false
	}
	return capsState(data)
}

func read(path string) string {
	data, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(data))
}

func battery(root string) string {
	entries, err := os.ReadDir(root)
	if err != nil {
		return ""
	}
	// Prefer the laptop battery and exclude peripheral-device batteries.
	sort.SliceStable(entries, func(i, j int) bool {
		return strings.HasPrefix(entries[i].Name(), "BAT") && !strings.HasPrefix(entries[j].Name(), "BAT")
	})
	for _, entry := range entries {
		path := filepath.Join(root, entry.Name())
		if read(filepath.Join(path, "type")) != "Battery" || read(filepath.Join(path, "scope")) == "Device" {
			continue
		}
		amount, err := strconv.Atoi(read(filepath.Join(path, "capacity")))
		if err != nil || amount < 0 || amount > 100 {
			continue
		}
		text := fmt.Sprintf("Battery %d%%", amount)
		switch read(filepath.Join(path, "status")) {
		case "Charging":
			text += " · Charging"
		case "Full":
			text += " · Fully charged"
		}
		return text
	}
	return ""
}

func main() {
	if len(os.Args) != 2 {
		os.Exit(2)
	}
	var result string
	switch os.Args[1] {
	case "caps", "probe":
		runtime := os.Getenv("XDG_RUNTIME_DIR")
		if runtime == "" {
			runtime = "/run/user/" + strconv.Itoa(os.Getuid())
		}
		active, known := caps(runtime, os.Getenv("HYPRLAND_INSTANCE_SIGNATURE"))
		if os.Args[1] == "probe" {
			_ = json.NewEncoder(os.Stdout).Encode(map[string]bool{"ok": known, "capsLock": active})
			return
		}
		if known && active {
			result = "Caps Lock is on"
		}
	case "battery":
		result = battery("/sys/class/power_supply")
	default:
		os.Exit(2)
	}
	fmt.Println(result)
}
