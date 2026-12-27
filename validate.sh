#!/bin/zsh
set -eu
cd "${0:A:h}"
config="$HOME/Library/Application Support/CanonStudioDev/printer.local"
[[ -r "$config" ]] || config=printer.local
read -r printer_host < "$config"
[[ -n "$printer_host" && "$printer_host" != *[^A-Za-z0-9.-]* ]] || exit 1
check_media() {
 ipptool -T 5 -tv -d media="$1" -d paper="$2" -d mode="$3" -d quality="$4" ipp://${printer_host}:631/ipp/print ValidateWiFi.test
}
check_media na_letter_8.5x11in stationery color 4
check_media iso_a4_210x297mm stationery monochrome 4
check_media na_index-4x6_4x6in photographic color 5
check_media iso_dl_110x220mm envelope monochrome 4
