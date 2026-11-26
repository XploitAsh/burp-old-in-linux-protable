# Burp Suite (Portable) — Isolated JDK 8 Launcher for Linux

A small helper that runs an older Burp Suite build on Linux (Kali and others)
using an **isolated OpenJDK 8** environment, without touching or breaking your
system's default Java (JDK 17 / 21 / etc.).

Older Burp builds require Java 8. Modern distros ship Java 17/21, so Burp fails
to start. This installer sets up a self-contained JDK 8 under `/opt/jdk-8` and
wires up a launcher — leaving every other JDK on your system untouched.

> **Note:** This repository contains **only the scripts and launcher**. It does
> **not** include Burp Suite or any loader/keygen. You must supply your own
> legally obtained Burp Suite `.jar` (and, if you use one, your loader `.jar`).

## What it does

- Downloads and installs an isolated **Eclipse Temurin OpenJDK 8** into `/opt/jdk-8`
- Creates a dedicated `java8` command at `/usr/local/bin/java8`
- **Leaves your system default `java` unchanged** (no `update-alternatives`, no
  changes to `/usr/bin/java`)
- Auto-detects the Burp `.jar` (and loader `.jar`, if present) in the folder
- Generates `run.sh` and adds a Kali menu / desktop shortcut

## Requirements

- A Linux system (x86_64 or aarch64)
- `sudo` / root privileges
- Internet connection (to download JDK 8)
- Your own Burp Suite `.jar` placed in this folder

## Usage

1. Put your Burp Suite `.jar` (and loader `.jar`, if you use one) in this folder.
2. Run the installer **once**:

   ```bash
   sudo ./install.sh
   ```

3. Launch Burp any time after that:

   ```bash
   ./run.sh
   ```

   …or use the **Burp Suite Pro (JDK 8)** entry in the applications menu /
   desktop shortcut.

## Why isolated JDK 8?

- Your other JDKs (17, 21, …) stay fully intact
- `java -version` still shows your system default
- Burp always runs on JDK 8 via `/opt/jdk-8`, regardless of what else is installed
- No system-wide `PATH` changes — the launcher sets `PATH` only for its own process

## Files

| File             | Purpose                                      |
|------------------|----------------------------------------------|
| `install.sh`     | One-time installer (isolated JDK 8 + launcher) |
| `run.sh`         | Day-to-day launcher (auto-generated/updated)  |
| `burp-icon.png`  | Application icon                             |

## License / legal

These scripts are provided as-is for convenience. Burp Suite is a product of
PortSwigger Ltd. — obtain it through official channels and comply with its
license. Do not redistribute Burp Suite or any cracked/keygen binaries.
