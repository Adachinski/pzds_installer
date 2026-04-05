# Project Zomboid Dedicated Server Installer

This script installs the unstable version of Project Zomboid dedicated server on Ubuntu environments. It sets up systemd services for automatic server management, including periodic restarts at 6:00, 12:00, and 18:00 to synchronize server updates and mods.

## Tested Environment
- Ubuntu 22.04.5 LTS

## Installation

1. Clone or download this repository.
2. Run the installer as root:
   ```bash
   sudo ./bin/install-pzserver.sh
   ```
3. (Optional) Set the admin password via environment variable or prompt:
   ```bash
   sudo PZ_ADMIN_PASSWORD=your_password ./bin/install-pzserver.sh
   ```
   If not set, you will be prompted during installation. Leaving it empty skips admin password configuration.

4. (Optional) Specify a custom systemd directory:
   ```bash
   sudo ./bin/install-pzserver.sh --system-dir /path/to/systemd/files
   ```

The installer will:
- Create a service user (`pzserver`).
- Install required packages (e.g., SteamCMD dependencies).
- Download and install SteamCMD and Project Zomboid server (unstable branch).
- Copy systemd unit files to `/etc/systemd/system/` and enable them.

## Usage

- Start the server: `sudo systemctl start pzserver`
- Stop the server: `sudo systemctl stop pzserver`
- Check status: `sudo systemctl status pzserver`
- View logs: `sudo journalctl -u pzserver -f`

The server restarts automatically at 6:00, 12:00, and 18:00 via `pzserver-restart.timer`.

## Configuration

- Server files are installed in `/home/pzserver/pzserver/`.
- Configuration files: `/home/pzserver/Zomboid/Server/servertest.ini`
- Admin password: Set during installation or manually edit the config.
