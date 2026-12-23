#!/usr/bin/env bash
#
# Install Docker, Docker Compose, Python 3.9+ (with pip), and Django
# on Ubuntu / Debian. Safe to re-run: already installed tools are skipped.
#

set -euo pipefail

readonly MIN_PYTHON_MAJOR=3
readonly MIN_PYTHON_MINOR=9

APT_UPDATED=0
OS_ID=""
OS_CODENAME=""
OS_PRETTY=""

log() {
  printf '%s\n' "$*"
}

info() {
  printf '[INFO] %s\n' "$*"
}

ok() {
  printf '[OK] %s\n' "$*"
}

warn() {
  printf '[WARN] %s\n' "$*" >&2
}

err() {
  printf '[ERROR] %s\n' "$*" >&2
}

have_cmd() {
  command -v "$1" >/dev/null 2>&1
}

# Run a command as root, whether the script itself is root or a regular user.
run_root() {
  if [[ "${EUID}" -eq 0 ]]; then
    "$@"
  else
    sudo "$@"
  fi
}

require_privileges() {
  if [[ "${EUID}" -eq 0 ]]; then
    ok "Running as root."
    return
  fi

  if ! have_cmd sudo; then
    err "sudo is required when the script is not run as root."
    exit 1
  fi

  if ! sudo -n true 2>/dev/null; then
    info "Root privileges are required; sudo may prompt for a password."
    sudo -v
  fi

  ok "Running as user '${USER:-unknown}' with sudo."
}

detect_os() {
  if [[ ! -f /etc/os-release ]]; then
    err "Cannot detect the operating system: /etc/os-release is missing."
    exit 1
  fi

  # shellcheck disable=SC1091
  . /etc/os-release

  OS_ID="${ID:-}"
  OS_CODENAME="${VERSION_CODENAME:-}"
  OS_PRETTY="${PRETTY_NAME:-unknown}"

  case "${OS_ID}" in
    ubuntu | debian) ;;
    *)
      case " ${ID_LIKE:-} " in
        *" ubuntu "* | *" debian "*) ;;
        *)
          err "This script supports Ubuntu / Debian only (detected: ${OS_PRETTY})."
          exit 1
          ;;
      esac
      ;;
  esac

  if [[ -z "${OS_CODENAME}" ]]; then
    err "Could not determine VERSION_CODENAME from /etc/os-release."
    exit 1
  fi

  ok "Detected supported OS: ${OS_PRETTY}"
}

apt_update_once() {
  if [[ "${APT_UPDATED}" -eq 0 ]]; then
    info "Updating apt package index..."
    run_root apt-get update -y
    APT_UPDATED=1
  fi
}

apt_install() {
  apt_update_once
  run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
}

# Force a fresh apt update, for example after adding a new repository.
apt_update_force() {
  APT_UPDATED=0
  apt_update_once
}

python_meets_requirement() {
  have_cmd python3 || return 1
  python3 - "${MIN_PYTHON_MAJOR}" "${MIN_PYTHON_MINOR}" <<'PY'
import sys

major = int(sys.argv[1])
minor = int(sys.argv[2])
sys.exit(0 if sys.version_info >= (major, minor) else 1)
PY
}

python_version_string() {
  python3 -c 'import sys; print(".".join(map(str, sys.version_info[:3])))'
}

pip_available() {
  have_cmd python3 && python3 -m pip --version >/dev/null 2>&1
}

django_installed() {
  have_cmd python3 && python3 -c "import django" >/dev/null 2>&1
}

django_version_string() {
  python3 -c "import django; print(django.get_version())"
}

docker_installed() {
  have_cmd docker && docker --version >/dev/null 2>&1
}

compose_plugin_installed() {
  docker_installed && docker compose version >/dev/null 2>&1
}

compose_standalone_installed() {
  have_cmd docker-compose && docker-compose --version >/dev/null 2>&1
}

compose_installed() {
  compose_plugin_installed || compose_standalone_installed
}

compose_version_string() {
  if compose_plugin_installed; then
    docker compose version
  elif compose_standalone_installed; then
    docker-compose --version
  else
    printf '%s\n' "not installed"
    return 1
  fi
}

install_docker_prerequisites() {
  apt_install ca-certificates curl gnupg
}

install_docker_from_official_repo() {
  local distro_id arch keyring repo_list

  distro_id="${OS_ID}"
  if [[ "${distro_id}" != "ubuntu" && "${distro_id}" != "debian" ]]; then
    if [[ " ${ID_LIKE:-} " == *" ubuntu "* ]]; then
      distro_id="ubuntu"
    else
      distro_id="debian"
    fi
  fi

  info "Installing Docker Engine from the official Docker repository..."
  install_docker_prerequisites

  run_root install -m 0755 -d /etc/apt/keyrings
  keyring="/etc/apt/keyrings/docker.asc"
  repo_list="/etc/apt/sources.list.d/docker.list"

  if [[ ! -f "${keyring}" ]]; then
    run_root curl -fsSL "https://download.docker.com/linux/${distro_id}/gpg" -o "${keyring}"
    run_root chmod a+r "${keyring}"
  fi

  arch="$(dpkg --print-architecture)"
  printf 'deb [arch=%s signed-by=%s] https://download.docker.com/linux/%s %s stable\n' \
    "${arch}" "${keyring}" "${distro_id}" "${OS_CODENAME}" \
    | run_root tee "${repo_list}" >/dev/null

  apt_update_force
  apt_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
}

install_docker_from_distro() {
  info "Installing Docker from the distribution repositories (docker.io)..."
  apt_install docker.io
}

ensure_docker_running() {
  if ! docker_installed; then
    return
  fi

  if docker info >/dev/null 2>&1; then
    ok "Docker daemon is reachable."
    return
  fi

  info "Docker is installed, but the daemon is not reachable yet. Trying to start it..."

  if have_cmd systemctl; then
    run_root systemctl enable --now docker >/dev/null 2>&1 || true
  elif have_cmd service; then
    run_root service docker start >/dev/null 2>&1 || true
  fi

  if docker info >/dev/null 2>&1; then
    ok "Docker daemon started."
  else
    warn "Docker CLI is installed, but the daemon is not running in this environment."
  fi
}

add_user_to_docker_group() {
  if [[ "${EUID}" -eq 0 ]]; then
    return
  fi

  if ! getent group docker >/dev/null 2>&1; then
    return
  fi

  if id -nG "${USER}" | tr ' ' '\n' | grep -qx docker; then
    ok "User '${USER}' is already in the docker group."
    return
  fi

  info "Adding user '${USER}' to the docker group..."
  run_root usermod -aG docker "${USER}"
  warn "Log out and back in (or run 'newgrp docker') to use Docker without sudo."
}

install_docker() {
  if docker_installed; then
    ok "Docker is already installed: $(docker --version)"
    ensure_docker_running
    add_user_to_docker_group
    return
  fi

  info "Docker is not installed. Installation will start now."

  # Run the official installer in a subshell so a failure can fall back cleanly
  # even when this function is invoked from an if/|| context.
  official_status=0
  (
    set -euo pipefail
    install_docker_from_official_repo
  ) || official_status=$?

  if [[ "${official_status}" -eq 0 ]] && docker_installed; then
    ok "Docker Engine installed from the official repository."
  else
    warn "Official Docker repository install failed. Falling back to distribution packages."
    install_docker_from_distro
  fi

  if ! docker_installed; then
    err "Docker installation finished, but the docker command is still unavailable."
    exit 1
  fi

  ok "Docker installed: $(docker --version)"
  ensure_docker_running
  add_user_to_docker_group
}

install_compose_packages() {
  # Prefer the Compose v2 plugin, then distro packages, then the legacy binary.
  if apt-cache show docker-compose-plugin >/dev/null 2>&1; then
    info "Installing docker-compose-plugin..."
    apt_install docker-compose-plugin
    return
  fi

  if apt-cache show docker-compose-v2 >/dev/null 2>&1; then
    info "Installing docker-compose-v2 (provides 'docker compose')..."
    apt_install docker-compose-v2
    return
  fi

  if apt-cache show docker-compose >/dev/null 2>&1; then
    info "Installing docker-compose (standalone)..."
    apt_install docker-compose
    return
  fi

  err "No Docker Compose package was found in the configured apt repositories."
  exit 1
}

install_docker_compose() {
  if compose_plugin_installed; then
    ok "Docker Compose plugin is already installed: $(docker compose version)"
    if compose_standalone_installed; then
      ok "Standalone docker-compose is also available: $(docker-compose --version)"
    fi
    return
  fi

  if compose_standalone_installed; then
    ok "Standalone docker-compose is already installed: $(docker-compose --version)"
    info "Compose v2 plugin ('docker compose') is not available; the standalone binary will be used."
    return
  fi

  info "Docker Compose is not installed. Installation will start now."
  apt_update_once
  install_compose_packages

  if compose_plugin_installed; then
    ok "Docker Compose plugin installed: $(docker compose version)"
  elif compose_standalone_installed; then
    ok "Standalone docker-compose installed: $(docker-compose --version)"
  else
    err "Docker Compose installation finished, but neither 'docker compose' nor 'docker-compose' works."
    exit 1
  fi
}

install_newer_python_if_needed() {
  local candidate

  for candidate in python3.13 python3.12 python3.11 python3.10 python3.9; do
    if have_cmd "${candidate}" && "${candidate}" - "${MIN_PYTHON_MAJOR}" "${MIN_PYTHON_MINOR}" <<'PY'
import sys
major = int(sys.argv[1])
minor = int(sys.argv[2])
sys.exit(0 if sys.version_info >= (major, minor) else 1)
PY
    then
      info "Found ${candidate} ($("${candidate}" --version 2>&1))."
      if ! python_meets_requirement; then
        warn "Default python3 is older than ${MIN_PYTHON_MAJOR}.${MIN_PYTHON_MINOR}; ${candidate} is available."
      fi
      return 0
    fi
  done

  return 1
}

install_python() {
  if python_meets_requirement; then
    ok "Python is already installed and meets the requirement (>= ${MIN_PYTHON_MAJOR}.${MIN_PYTHON_MINOR}): Python $(python_version_string)"
  else
    if have_cmd python3; then
      warn "Python $(python_version_string) is installed, but version ${MIN_PYTHON_MAJOR}.${MIN_PYTHON_MINOR}+ is required."
    else
      info "Python 3 is not installed."
    fi

    info "Installing Python 3..."
    apt_install python3 python3-venv

    if ! python_meets_requirement; then
      info "Default python3 is still older than ${MIN_PYTHON_MAJOR}.${MIN_PYTHON_MINOR}. Trying versioned packages..."
      apt_install python3.12 python3.12-venv || true
      apt_install python3.11 python3.11-venv || true
      apt_install python3.10 python3.10-venv || true
      apt_install python3.9 python3.9-venv || true
    fi

    if python_meets_requirement; then
      ok "Python installed: Python $(python_version_string)"
    elif install_newer_python_if_needed && python_meets_requirement; then
      ok "Python installed: Python $(python_version_string)"
    else
      err "Python ${MIN_PYTHON_MAJOR}.${MIN_PYTHON_MINOR}+ is required, but a suitable interpreter was not found."
      exit 1
    fi
  fi

  if pip_available; then
    ok "pip is already installed: $(python3 -m pip --version)"
  else
    info "pip is not installed. Installing python3-pip..."
    apt_install python3-pip
    if ! pip_available; then
      err "pip installation finished, but 'python3 -m pip' is still unavailable."
      exit 1
    fi
    ok "pip installed: $(python3 -m pip --version)"
  fi
}

pip_supports_break_system_packages() {
  python3 -m pip install --help 2>/dev/null | grep -q -- '--break-system-packages'
}

install_django() {
  local -a pip_args
  local pip_log
  local pip_status

  if django_installed; then
    ok "Django is already installed: $(django_version_string)"
    return
  fi

  info "Django is not installed. Installing Django with pip..."

  pip_args=(install Django)
  if [[ "${EUID}" -ne 0 ]]; then
    pip_args=(install --user Django)
  fi

  pip_log="$(mktemp)"
  set +e
  python3 -m pip "${pip_args[@]}" >"${pip_log}" 2>&1
  pip_status=$?
  set -e

  if [[ "${pip_status}" -ne 0 ]]; then
    if grep -Eqi 'externally-managed-environment|externally managed' "${pip_log}"; then
      warn "pip refused a system-wide install (PEP 668). Retrying with --break-system-packages..."
      if pip_supports_break_system_packages; then
        if [[ "${EUID}" -ne 0 ]]; then
          python3 -m pip install --user --break-system-packages Django
        else
          python3 -m pip install --break-system-packages Django
        fi
      else
        cat "${pip_log}" >&2
        rm -f "${pip_log}"
        err "pip reported an externally managed environment, but --break-system-packages is not supported."
        exit 1
      fi
    else
      cat "${pip_log}" >&2
      rm -f "${pip_log}"
      err "Failed to install Django with pip."
      exit 1
    fi
  else
    cat "${pip_log}"
  fi

  rm -f "${pip_log}"

  if ! django_installed; then
    err "Django installation finished, but Python still cannot import django."
    exit 1
  fi

  ok "Django installed: $(django_version_string)"
}

print_summary() {
  log
  log "========== Installation summary =========="
  log "Docker:          $(docker --version)"
  log "Docker Compose:  $(compose_version_string)"
  if compose_plugin_installed && compose_standalone_installed; then
    log "docker-compose:  $(docker-compose --version)"
  fi
  log "Python:          $(python3 --version)"
  log "pip:             $(python3 -m pip --version)"
  log "Django:          $(django_version_string)"
  log "=========================================="
  ok "All required development tools are ready."
}

main() {
  log "Starting development tools installation..."
  require_privileges
  detect_os
  install_docker
  install_docker_compose
  install_python
  install_django
  print_summary
}

main "$@"
