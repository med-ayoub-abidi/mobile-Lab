#pragma once

// Copy this file to secrets.h and replace the placeholder values.
// secrets.h is git-ignored and is never committed.

#define WIFI_SSID "your-wifi-ssid"
#define WIFI_PASSWORD "your-wifi-password"

// Symfony API endpoint used by POST /api/measurements.
// Use the host machine's LAN IP when the ESP32 is not running on localhost.
#define API_URL "http://192.168.1.10:8080/api/measurements"
