#!/usr/bin/env bash
_CS_DEFAULT_URL="https://raw.githubusercontent.com/Dimtar/silo-server-proxmox/main"
_cs_boot="${COMMUNITY_SCRIPTS_CORE_DIR:-$(dirname "${BASH_SOURCE[0]}")/../../core}/core/build.func"
source "$_cs_boot" 2>/dev/null || source <(curl -fsSL "${COMMUNITY_SCRIPTS_CORE_URL:-https://raw.githubusercontent.com/community-scripts/core/main}/core/build.func")
# Copyright (c) 2021-2026 community-scripts ORG
# Author: Dimtar
# License: MIT | https://github.com/Dimtar/silo-server-proxmox/raw/main/LICENSE
# Source: https://github.com/Silo-Server/silo-server

APP="Silo-Server"
var_tags="${var_tags:-media;streaming}"
var_cpu="${var_cpu:-4}"
var_ram="${var_ram:-8192}"
var_disk="${var_disk:-32}"
var_os="${var_os:-debian}"
var_version="${var_version:-13}"
var_arm64="${var_arm64:-yes}"
var_unprivileged="${var_unprivileged:-1}"
var_gpu="${var_gpu:-yes}"

header_info "$APP"
variables
color
catch_errors

function update_script() {
  header_info
  check_container_storage
  check_container_resources

  if [[ ! -d /opt/silo-server ]]; then
    msg_error "No ${APP} Installation Found!"
    exit
  fi

  if check_for_gh_branch "silo-server" "Silo-Server/silo-server" "main"; then
    NODE_VERSION="24" NODE_MODULE="pnpm@^10" setup_nodejs
    GO_VERSION="1.27" setup_go

    fetch_and_deploy_gh_branch "silo-server" "Silo-Server/silo-server" "main"

    msg_info "Building Silo Server"
    cd /opt/silo-server
    $STD env TMPDIR=/var/tmp make build
    msg_ok "Built Silo Server"

    msg_info "Stopping Service"
    systemctl stop silo-server
    msg_ok "Stopped Service"

    CLEAN_INSTALL=1 fetch_and_deploy_gh_release "silo-ffmpeg" "Silo-Server/silo-ffmpeg" "prebuild" "v$(sed -n 's/^ARG SILO_FFMPEG_VERSION=//p' /opt/silo-server/Dockerfile)" "/opt/silo-ffmpeg" "silo-ffmpeg-*-linux-$(arch_resolve).tar.gz"
    ldconfig

    msg_info "Starting Service"
    install -m 755 /opt/silo-server/silo /usr/local/bin/silo
    systemctl start silo-server
    msg_ok "Started Service"
    msg_ok "Updated successfully!"
  fi
  exit
}

start
build_container
description

msg_ok "Completed Successfully!\n"
echo -e "${CREATING}${GN}${APP} setup has been successfully initialized!${CL}"
echo -e "${INFO}${YW}Access it using the following URL:${CL}"
echo -e "${GATEWAY}${BGN}http://${IP}:8090${CL}"
