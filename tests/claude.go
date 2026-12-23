package main

import (
	"encoding/json"
	"fmt"
	"io"
	"os"
	"slices"
)

func main() {
	args := os.Args[1:]
	if slices.Contains(args, "--bare") {
		var request struct {
			ID      string `json:"request_id"`
			Request struct{ Subtype string }
		}
		input, err := io.ReadAll(os.Stdin)
		if err != nil {
			panic(err)
		}
		if err := json.Unmarshal(input, &request); err != nil || request.Request.Subtype != "get_settings" {
			panic(fmt.Sprintf("expected get_settings, received %q: %v", input, err))
		}
		flag := func(name string) string { return args[slices.Index(args, name)+1] }
		if flag("--model") != "opus" || flag("--advisor") != "fable" || !slices.Contains(args, "--no-session-persistence") {
			panic("wrong alias probe")
		}
		var settings struct{ Env map[string]string }
		if err := json.Unmarshal([]byte(flag("--settings")), &settings); err != nil {
			panic(err)
		}
		for _, key := range []string{"ANTHROPIC_DEFAULT_FABLE_MODEL", "ANTHROPIC_DEFAULT_OPUS_MODEL"} {
			if value, ok := settings.Env[key]; !ok || value != "" {
				panic("probe did not clear " + key)
			}
		}
		advisor := "claude-fable-5-1"
		if os.Getenv("FAKE_CLAUDE_UNRESOLVED") != "" {
			advisor = "fable"
		}
		fmt.Printf(`{"response":{"request_id":%q,"response":{"applied":{"model":"claude-opus-5-5","advisor":%q},"sources":[{"source":"userSettings","settings":%s},{"source":"flagSettings","settings":%s}]}}}`+"\n", request.ID, advisor, os.Getenv("FAKE_USER_SETTINGS"), flag("--settings"))
		return
	}
	data, err := json.Marshal(args)
	if err != nil {
		panic(err)
	}
	if err := os.WriteFile(os.Getenv("FAKE_CLAUDE_LAUNCH"), data, 0600); err != nil {
		panic(err)
	}
	if slices.Contains(args, "interrupt") {
		process, err := os.FindProcess(os.Getpid())
		if err != nil {
			panic(err)
		}
		panic(process.Kill())
	}
	if slices.Contains(args, "fail") {
		os.Exit(37)
	}
}
