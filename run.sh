#!/usr/bin/env bash
# Auto-generated runner for Burp Suite Loader with isolated JDK 8

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="/opt/jdk-8/bin:$PATH"

JAVA8_BIN="/opt/jdk-8/bin/java"
if [ ! -x "$JAVA8_BIN" ]; then
    if command -v java8 >/dev/null 2>&1; then
        JAVA8_BIN="java8"
    else
        echo "[!] Error: JDK 8 (/opt/jdk-8/bin/java) not found!"
        exit 1
    fi
fi

# Dynamically locate loader jar in current directory
LOADER=$(find "$DIR" -maxdepth 1 -type f \( -iname "*loader*.jar" -o -iname "*keygen*.jar" \) | head -n 1)

if [ -z "$LOADER" ]; then
    echo "[!] Error: Loader JAR not found in $DIR"
    exit 1
fi

echo "[*] Launching Burp Suite Loader with isolated JDK 8..."
exec "$JAVA8_BIN" -jar "$LOADER" "$@"
