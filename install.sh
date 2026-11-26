#!/usr/bin/env bash
# ==============================================================================
# Script: install.sh
# Description: Installs an isolated OpenJDK 8 environment (Adoptium Temurin)
#              without altering or breaking system default Java (JDK 17/21/etc.).
#              Auto-detects loader and Burp JARs, configures direct launcher
#              in desktop shortcuts and run.sh to start Burp Suite Pro directly.
# ==============================================================================

set -euo pipefail

# ANSI Color Codes
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${BLUE}====================================================${NC}"
echo -e "${GREEN}   Isolated JDK 8 & Burp Suite Auto-Installer   ${NC}"
echo -e "${BLUE}====================================================${NC}"

# Check for root/sudo privileges
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}[!] Error: Root privileges required.${NC}"
    echo -e "Please run with: ${YELLOW}sudo ./install.sh${NC}"
    exit 1
fi

# Detect Real User & Home Directory
REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo -e "[*] Working Directory: ${YELLOW}$SCRIPT_DIR${NC}"
echo -e "[*] Target User:      ${YELLOW}$REAL_USER${NC} ($REAL_HOME)"

# Remove any obsolete keygen.sh if left from previous runs
rm -f "$SCRIPT_DIR/keygen.sh"

# ------------------------------------------------------------------------------
# 1. Dynamically Detect JAR Files in Current Directory
# ------------------------------------------------------------------------------
echo -e "[*] Scanning for JAR files in $SCRIPT_DIR..."

LOADER_JAR=$(find "$SCRIPT_DIR" -maxdepth 1 -type f \( -iname "*loader*.jar" -o -iname "*keygen*.jar" \) | head -n 1)
BURP_JAR=$(find "$SCRIPT_DIR" -maxdepth 1 -type f \( -iname "burpsuite*.jar" -o -iname "burp*.jar" \) | grep -v -F "$LOADER_JAR" | head -n 1)

if [ -z "$LOADER_JAR" ]; then
    echo -e "${RED}[!] Error: Loader JAR not found in $SCRIPT_DIR!${NC}"
    exit 1
fi

if [ -z "$BURP_JAR" ]; then
    echo -e "${RED}[!] Error: Burp Suite JAR not found in $SCRIPT_DIR!${NC}"
    exit 1
fi

echo -e "[*] Found Loader JAR: ${GREEN}$(basename "$LOADER_JAR")${NC}"
echo -e "[*] Found Burp JAR:   ${GREEN}$(basename "$BURP_JAR")${NC}"

# ------------------------------------------------------------------------------
# 2. Architecture Detection
# ------------------------------------------------------------------------------
ARCH=$(uname -m)
case "$ARCH" in
    x86_64)
        JDK_ARCH="x64"
        ;;
    aarch64|arm64)
        JDK_ARCH="aarch64"
        ;;
    *)
        echo -e "${RED}[!] Error: Unsupported architecture: $ARCH${NC}"
        exit 1
        ;;
esac

echo -e "[*] Architecture:     ${GREEN}$JDK_ARCH${NC}"

# ------------------------------------------------------------------------------
# 3. Check & Install Dependencies (curl, tar)
# ------------------------------------------------------------------------------
for cmd in curl tar; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo -e "[*] Installing missing dependency: $cmd..."
        apt-get update -qq && apt-get install -y -qq "$cmd"
    fi
done

# ------------------------------------------------------------------------------
# 4. Setup Isolated JDK 8 (Adoptium Temurin 8)
# ------------------------------------------------------------------------------
INSTALL_DIR="/opt/jdk-8"
JAVA8_BIN="$INSTALL_DIR/bin/java"

if [ -x "$JAVA8_BIN" ] && "$JAVA8_BIN" -version 2>&1 | grep -q '1.8'; then
    echo -e "${GREEN}[+] JDK 8 is already installed at /opt/jdk-8. Skipping download.${NC}"
else
    echo -e "[*] Downloading OpenJDK 8 (Eclipse Temurin) for Linux $JDK_ARCH..."
    TEMP_DIR=$(mktemp -d)
    TAR_PATH="$TEMP_DIR/temurin-jdk8.tar.gz"

    DOWNLOAD_URL="https://api.adoptium.net/v3/binary/latest/8/ga/linux/${JDK_ARCH}/jdk/hotspot/normal/eclipse"

    curl -L -f --progress-bar "$DOWNLOAD_URL" -o "$TAR_PATH" || {
        echo -e "${RED}[!] Download failed! Check your internet connection.${NC}"
        rm -rf "$TEMP_DIR"
        exit 1
    }

    echo -e "[*] Extracting JDK 8 to $INSTALL_DIR..."
    rm -rf "$INSTALL_DIR"
    mkdir -p "$INSTALL_DIR"
    tar -xzf "$TAR_PATH" -C "$INSTALL_DIR" --strip-components=1
    rm -rf "$TEMP_DIR"
    echo -e "${GREEN}[+] JDK 8 installed successfully.${NC}"
fi

# ------------------------------------------------------------------------------
# 5. Create Dedicated Global Symlink (Preserving System Java)
# ------------------------------------------------------------------------------
# Default /usr/bin/java and update-alternatives remain 100% untouched.
ln -sf "$INSTALL_DIR/bin/java" /usr/local/bin/java8
ln -sf "$INSTALL_DIR/bin/javac" /usr/local/bin/javac8 2>/dev/null || true

echo -e "${GREEN}[+] Created dedicated command: /usr/local/bin/java8${NC}"
echo -e "[*] System Default Java: $(java -version 2>&1 | head -n 1 || echo 'None')"
echo -e "[*] Dedicated Java 8:    $("$JAVA8_BIN" -version 2>&1 | head -n 1)"

# ------------------------------------------------------------------------------
# 6. Download Application Icon
# ------------------------------------------------------------------------------
ICON_PATH="$SCRIPT_DIR/burp-icon.png"
ICON_URL="https://static-cdn.jtvnw.net/jtv_user_pictures/302582b8-3d3f-4f67-aabf-b34c5df812d2-profile_image-300x300.png"

echo -e "[*] Downloading application logo from URL..."
if curl -sL -f "$ICON_URL" -o "$ICON_PATH" && [ -s "$ICON_PATH" ]; then
    echo -e "${GREEN}[+] Icon downloaded successfully.${NC}"
else
    echo -e "[*] Fallback: extracting icon from JAR..."
    tar -xf "$BURP_JAR" resources/Media/icon64.png 2>/dev/null && {
        mv resources/Media/icon64.png "$ICON_PATH"
        rm -rf resources
    } || true
fi
chown "$REAL_USER:$REAL_USER" "$ICON_PATH" 2>/dev/null || true

# ------------------------------------------------------------------------------
# 7. Create Dedicated Launcher Script (run.sh)
# ------------------------------------------------------------------------------
RUN_SCRIPT="$SCRIPT_DIR/run.sh"

cat <<'EOF' > "$RUN_SCRIPT"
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
EOF

chmod +x "$RUN_SCRIPT"
chown "$REAL_USER:$REAL_USER" "$RUN_SCRIPT"

echo -e "${GREEN}[+] Loader runner created: run.sh${NC}"

# ------------------------------------------------------------------------------
# 8. Create Kali Linux Menu & Desktop Shortcuts (.desktop)
# ------------------------------------------------------------------------------
APP_ENTRY="/usr/share/applications/burpsuite-pro-jdk8.desktop"
USER_APP_DIR="$REAL_HOME/.local/share/applications"
DESKTOP_DIR="$REAL_HOME/Desktop"

# Direct execution command for desktop launcher
DIRECT_EXEC="sh -c 'PATH=\"/opt/jdk-8/bin:\$PATH\" exec /usr/local/bin/java8 -Xbootclasspath/p:\"$LOADER_JAR\" -jar \"$BURP_JAR\"'"

cat <<EOF > "$APP_ENTRY"
[Desktop Entry]
Version=1.0
Type=Application
Name=Burp Suite Pro (JDK 8)
Comment=Burp Suite Professional directly running on isolated JDK 8
Exec=$DIRECT_EXEC
Icon=$ICON_PATH
Path=$SCRIPT_DIR
Terminal=false
StartupNotify=true
Categories=03-webapp-analysis;03-02-web-application-proxies;Development;Security;
EOF

chmod 644 "$APP_ENTRY"

# Add to user applications menu
mkdir -p "$USER_APP_DIR"
cp "$APP_ENTRY" "$USER_APP_DIR/"
chown -R "$REAL_USER:$REAL_USER" "$USER_APP_DIR" 2>/dev/null || true

# Add to Desktop if directory exists
if [ -d "$DESKTOP_DIR" ]; then
    DESKTOP_FILE="$DESKTOP_DIR/burpsuite-pro-jdk8.desktop"
    cp "$APP_ENTRY" "$DESKTOP_FILE"
    chmod +x "$DESKTOP_FILE"
    chown "$REAL_USER:$REAL_USER" "$DESKTOP_FILE"

    if command -v gio >/dev/null 2>&1; then
        su - "$REAL_USER" -c "gio set '$DESKTOP_FILE' metadata::trusted true" 2>/dev/null || true
    fi
    echo -e "${GREEN}[+] Desktop shortcut created: $DESKTOP_FILE${NC}"
fi

echo -e "${GREEN}[+] Kali Application Menu entry added (03 - Web Application Analysis)${NC}"

echo -e "\n${BLUE}====================================================${NC}"
echo -e "${GREEN}             Setup Completed Successfully!          ${NC}"
echo -e "${BLUE}====================================================${NC}"
echo -e "1. Desktop & Menu Launcher directly runs Burp Suite Pro:"
echo -e "   ${YELLOW}PATH=\"/opt/jdk-8/bin:\$PATH\" java8 -Xbootclasspath/p:$(basename "$LOADER_JAR") -jar $(basename "$BURP_JAR")${NC}"
echo -e "2. Terminal runner (run.sh) launches the Loader GUI with isolated JDK 8:"
echo -e "   ${YELLOW}PATH=\"/opt/jdk-8/bin:\$PATH\" java8 -jar $(basename "$LOADER_JAR")${NC}"
echo -e "   Run from terminal anytime using: ${YELLOW}./run.sh${NC}"
echo -e "${BLUE}====================================================${NC}\n"
