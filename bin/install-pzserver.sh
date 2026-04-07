#!/usr/bin/env bash
set -euo pipefail

INSTALL_USER=pzserver
INSTALL_GROUP=pzserver
HOME_DIR=/home/pzserver
STEAMCMD_DIR=${HOME_DIR}/steamcmd
PZ_DIR=${HOME_DIR}/pzserver
SYSTEMD_DIR=/etc/systemd/system
SERVER_NAME=servertest
ADMIN_PASSWORD=${PZ_ADMIN_PASSWORD:-}
SYSTEM_FILES_DIR=""
POLKIT_FILES_DIR=""

error() {
  echo "ERROR: $*" >&2
  exit 1
}

info() {
  echo "INFO: $*"
}

run_as_pzserver() {
  if ! command -v sudo >/dev/null 2>&1; then
    error "sudo is required to run commands as $INSTALL_USER"
  fi

  sudo -u "$INSTALL_USER" "$@"
}

check_root() {
  if [ "$(id -u)" -ne 0 ]; then

    error "This script must be run as root."
  fi
}

detect_pkg_manager() {
  if command -v apt-get >/dev/null 2>&1; then
    echo apt
  else
    error "apt-get not found. This script requires apt package manager."
  fi
}

install_packages() {
  local manager="$1"
  info "Installing required packages with $manager"

  case "$manager" in
    apt)
      apt-get update
      DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        ca-certificates curl wget tar bzip2 lib32gcc-s1 lib32stdc++6
      ;;
    *)
      error "Unsupported package manager: $manager"
      ;;
  esac
}

create_service_user() {
  info "Creating service user and group: $INSTALL_USER:$INSTALL_GROUP"

  if ! getent group "$INSTALL_GROUP" >/dev/null 2>&1; then
    groupadd --system "$INSTALL_GROUP"
    info "Created group $INSTALL_GROUP"
  else
    info "Group $INSTALL_GROUP already exists"
  fi

  if ! id -u "$INSTALL_USER" >/dev/null 2>&1; then
    useradd --system --create-home --home-dir "$HOME_DIR" --shell /bin/bash --gid "$INSTALL_GROUP" "$INSTALL_USER"
    info "Created user $INSTALL_USER"
  else
    info "User $INSTALL_USER already exists"
  fi

  mkdir -p "$HOME_DIR"
  chown -R "$INSTALL_USER:$INSTALL_GROUP" "$HOME_DIR"
}

install_steamcmd() {
  if [ -x "$STEAMCMD_DIR/steamcmd.sh" ]; then
    info "SteamCMD already installed in $STEAMCMD_DIR"
    return
  fi

  info "Installing SteamCMD into $STEAMCMD_DIR"
  mkdir -p "$STEAMCMD_DIR"
  local tmpdir
  tmpdir=$(mktemp -d)
  trap 'rm -rf "${tmpdir:-}"' EXIT

  curl -L -o "$tmpdir/steamcmd_linux.tar.gz" \
    "https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz"

  tar -xzf "$tmpdir/steamcmd_linux.tar.gz" -C "$STEAMCMD_DIR"
  chmod +x "$STEAMCMD_DIR/steamcmd.sh"
  chown -R "$INSTALL_USER:$INSTALL_GROUP" "$STEAMCMD_DIR"

  rm -rf "$tmpdir"
  trap - EXIT
  info "SteamCMD installed"
}

install_pzserver() {
  info "Installing Project Zomboid dedicated server to $PZ_DIR"
  mkdir -p "$PZ_DIR"
  chown -R "$INSTALL_USER:$INSTALL_GROUP" "$PZ_DIR"

  run_as_pzserver "$STEAMCMD_DIR/steamcmd.sh" \
    +force_install_dir "$PZ_DIR" \
    +login anonymous \
    +app_update 380870 -beta unstable validate \
    +quit

  info "Project Zomboid server installed"
}

copy_systemd_units() {
  local src_dir="$1"
  if [ ! -d "$src_dir" ]; then
    error "Systemd unit directory not found: $src_dir"
  fi

  info "Copying systemd unit files from $src_dir to $SYSTEMD_DIR"
  cp -p "$src_dir"/pzserver.service "$SYSTEMD_DIR"
  cp -p "$src_dir"/pzserver-restart.service "$SYSTEMD_DIR"
  cp -p "$src_dir"/pzserver-restart.timer "$SYSTEMD_DIR"
  chmod 644 "$SYSTEMD_DIR"/pzserver.service "$SYSTEMD_DIR"/pzserver-restart.service "$SYSTEMD_DIR"/pzserver-restart.timer
  info "Systemd unit files copied"
}

copy_polkit_rules() {
  local src_dir="$1"
  if [ ! -d "$src_dir" ]; then
    error "Polkit rules directory not found: $src_dir"
  fi

  local polkit_dir="/etc/polkit-1/rules.d"
  if [ ! -d "$polkit_dir" ]; then
    mkdir -p "$polkit_dir"
    info "Created polkit rules directory: $polkit_dir"
  fi

  info "Copying polkit rule files from $src_dir to $polkit_dir"
  cp -p "$src_dir"/10-pzserver-service.rules "$polkit_dir"
  chmod 644 "$polkit_dir"/10-pzserver-service.rules
  info "Polkit rule files copied"
}

enable_systemd_units() {
  systemctl daemon-reload
  systemctl enable --now pzserver.service pzserver-restart.timer
  info "Enabled and started pzserver.service and pzserver-restart.timer"
}

configure_admin_password() {
  if [ -n "$ADMIN_PASSWORD" ]; then
    local env_file="/home/pzserver/admin_password.env"
    echo "PZ_ADMIN_PASSWORD=$ADMIN_PASSWORD" > "$env_file"
    chown "$INSTALL_USER:$INSTALL_GROUP" "$env_file"
    chmod 600 "$env_file"
    info "Admin password configured in $env_file"

    # pzserver.service を編集
    local service_file="$SYSTEMD_DIR/pzserver.service"
    if [ -f "$service_file" ]; then
      sed -i '/^ExecStart=/i EnvironmentFile=/home/pzserver/admin_password.env' "$service_file"
      sed -i 's|-servername servertest|-servername servertest -adminpassword $PZ_ADMIN_PASSWORD|' "$service_file"
      info "pzserver.service updated with admin password"
    fi
  fi
}

usage() {
  cat <<EOF
Usage: $0 [--system-dir DIR]

Options:
  --system-dir DIR  Use systemd unit files from DIR instead of the default sibling system/ directory.
  --help            Show this help message.

Environment variables:
  PZ_ADMIN_PASSWORD  Set the Project Zomboid admin password for the default server name ($SERVER_NAME).
EOF
}

main() {
  if [ "$#" -gt 0 ]; then
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --system-dir)
          shift
          SYSTEM_FILES_DIR=${1:-}
          if [ -z "$SYSTEM_FILES_DIR" ]; then
            error "--system-dir requires a path"
          fi
          ;;
        --help|-h)
          usage
          exit 0
          ;;
        *)
          error "Unknown argument: $1"
          ;;
      esac
      shift
    done
  fi

  check_root

  if [ -z "$ADMIN_PASSWORD" ]; then
    echo -n "Enter admin password for Project Zomboid server (leave empty to skip): "
    read -s ADMIN_PASSWORD
    echo
  fi

  local script_dir
  script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
  if [ -z "$SYSTEM_FILES_DIR" ]; then
    SYSTEM_FILES_DIR="$script_dir/../system"
  fi

  if [ -z "$POLKIT_FILES_DIR" ]; then
    POLKIT_FILES_DIR="$script_dir/../polkit"
  fi

  local pkg_manager
  pkg_manager=$(detect_pkg_manager)
  install_packages "$pkg_manager"
  create_service_user
  install_steamcmd
  install_pzserver
  copy_systemd_units "$SYSTEM_FILES_DIR"
  copy_polkit_rules "$POLKIT_FILES_DIR"
  configure_admin_password
  enable_systemd_units

  info "Project Zomboid dedicated server installation completed successfully."
}

main "$@"
