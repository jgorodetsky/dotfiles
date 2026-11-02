#!/usr/bin/env bash
# hex.sh - Hex (local voice dictation, the brew cask anomalyco/tap/hex) runs and opens at login,
# for dott's hex item. it drives Hex with the hex command inside Hex.app, which answers only
# while Hex runs (exit 3 when it doesn't; see docs/cli.md in github.com/anomalyco/hex).
#   hex.sh --check         exit 0 when Hex runs, opens at login and is ready to dictate; 1 when it
#                          isn't running or won't open at login; 3 when it waits for you (the
#                          microphone, Accessibility) or for its speech model; 4 without Hex
#   hex.sh --plan | apply  start Hex, then turn on its own Launch at Login
#   hex.sh window          open Hex's window (starts Hex first)
# --check and --plan only read. only you can allow the microphone and Accessibility: macOS asks.
set -euo pipefail

hex="${HEX_BIN:-/Applications/Hex.app/Contents/MacOS/hex}"

say() { printf '%s\n' "$*"; }
# ask runs a hex command for its JSON reply, so a Hex that hangs can't stall dott's scan
ask() { perl -e 'alarm shift; exec @ARGV' 15 "$hex" "$@" --json 2>/dev/null; }
field() { plutil -extract "$1" raw -o - - 2>/dev/null <<<"$2" || true; }
running() { ask status >/dev/null; }
at_login() { [[ "$(field message "$(ask launch-at-login || true)")" == *" is on" ]]; }

check() {
  if [ ! -x "$hex" ]; then
    say "Hex isn't installed"
    say "turn on the dictation group, then dott fix brew/hex"
    exit 4
  fi
  local st
  if ! st="$(ask status)"; then
    say "Hex isn't running"
    say "start it and open it at login"
    exit 1
  fi
  if ! at_login; then
    say "Hex runs but won't open at login"
    say "turn on its Launch at Login"
    exit 1
  fi
  if [ "$(field permissions.ready "$st")" != true ]; then
    local need=""
    [[ "$(field permissions.microphone "$st")" == needs-* ]] && need="the microphone"
    [[ "$(field permissions.accessibility "$st")" == needs-* ]] && need="${need:+$need and }Accessibility"
    if [ -n "$need" ]; then
      say "Hex waits for you to allow $need"
      say "pick open Hex's window and follow its setup"
    else
      say "Hex is still downloading its speech model ($(field model.name "$st"))"
      say "wait for the download to finish"
    fi
    exit 3
  fi
  say "Hex runs, opens at login and is ready ($(field model.name "$st"))"
  say "hold the shortcut, speak, let go: it pastes where you type"
}

plan() {
  running || say "start Hex: hex start (the first time, macOS asks for the microphone and Accessibility)"
  at_login || say "open Hex at login: hex launch-at-login on (Hex's own setting; it shows in Login Items)"
}

apply() {
  running || "$hex" start
  at_login || "$hex" launch-at-login on
}

case "${1:-}" in
  --check) check ;;
  --plan) plan ;;
  apply) apply ;;
  window) running || "$hex" start >/dev/null; "$hex" window show ;;
  *) sed -n '2,10p' "$0" >&2; exit 2 ;;
esac
