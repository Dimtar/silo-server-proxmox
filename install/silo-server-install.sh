#!/usr/bin/env bash

# Copyright (c) 2021-2026 community-scripts ORG
# Author: Dimtar
# License: MIT | https://github.com/Dimtar/silo-server-proxmox/raw/main/LICENSE
# Source: https://github.com/Silo-Server/silo-server

source /dev/stdin <<<"$FUNCTIONS_FILE_PATH"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

msg_info "Installing Dependencies"
$STD apt install -y \
  build-essential \
  git \
  pkg-config \
  redis-server \
  libvips-dev \
  fonts-noto-core \
  fonts-noto-cjk \
  libass9 \
  libbluray2 \
  libchromaprint1 \
  libdav1d7 \
  libdrm2 \
  libfontconfig1 \
  libfreetype6 \
  libfribidi0 \
  libgmp10 \
  libgnutls30t64 \
  libharfbuzz0b \
  libmp3lame0 \
  libopenmpt0t64 \
  libopus0 \
  libshaderc1 \
  libsvtav1enc2 \
  libtheora0 \
  libva2 \
  libva-drm2 \
  libvorbis0a \
  libvorbisenc2 \
  libvpx9 \
  libvulkan1 \
  libwebp7 \
  libwebpmux3 \
  libx264-164 \
  libx265-215 \
  libxml2 \
  libzimg2 \
  libzvbi0t64 \
  ocl-icd-libopencl1 \
  mesa-va-drivers
if [[ "$(arch_resolve)" == "amd64" ]]; then
  $STD apt install -y \
    libvpl2 \
    libmfx-gen1.2
fi
msg_ok "Installed Dependencies"

msg_info "Configuring Redis"
sed -i 's/^appendonly no/appendonly yes/' /etc/redis/redis.conf
systemctl enable -q redis-server
systemctl restart redis-server
msg_ok "Configured Redis"

PG_VERSION="18" PG_MODULES="pgvector" setup_postgresql
PG_DB_NAME="silo" PG_DB_USER="silo" PG_DB_EXTENSIONS="vector,pg_trgm,citext" setup_postgresql_db
NODE_VERSION="24" NODE_MODULE="pnpm@^10" setup_nodejs
GO_VERSION="1.27" setup_go

fetch_and_deploy_gh_branch "silo-server" "Silo-Server/silo-server" "main"
fetch_and_deploy_gh_release "silo-ffmpeg" "Silo-Server/silo-ffmpeg" "prebuild" "v$(sed -n 's/^ARG SILO_FFMPEG_VERSION=//p' /opt/silo-server/Dockerfile)" "/opt/silo-ffmpeg" "silo-ffmpeg-*-linux-$(arch_resolve).tar.gz"

msg_info "Configuring Silo FFmpeg"
cat <<EOF >/etc/ld.so.conf.d/silo-ffmpeg.conf
/opt/silo-ffmpeg/lib
EOF
ldconfig
ln -sf /opt/silo-ffmpeg/bin/ffmpeg /usr/local/bin/ffmpeg
ln -sf /opt/silo-ffmpeg/bin/ffprobe /usr/local/bin/ffprobe
$STD ffmpeg -version
msg_ok "Configured Silo FFmpeg"

setup_hwaccel

msg_info "Building Silo Server"
cd /opt/silo-server
$STD env TMPDIR=/var/tmp make build
install -m 755 silo /usr/local/bin/silo
msg_ok "Built Silo Server"

msg_info "Configuring Silo Server"
mkdir -p /var/lib/silo/{artwork,compat,plugins,transcode}
cat <<EOF >/opt/silo-server.env
PORT=8090
JF_PORT=8096
ABS_PORT=13378
DATABASE_URL=postgres://silo:${PG_DB_PASS}@127.0.0.1:5432/silo?sslmode=disable
REDIS_URL=redis://127.0.0.1:6379
SECRET_KEY=$(openssl rand -base64 48)
SILO_PLUGIN_CACHE_DIR=/var/lib/silo/plugins
SILO_TRANSCODE_DIR=/var/lib/silo/transcode
EOF
chmod 600 /opt/silo-server.env
msg_ok "Configured Silo Server"

msg_info "Creating Service"
cat <<EOF >/etc/systemd/system/silo-server.service
[Unit]
Description=Silo Server
Wants=network-online.target
After=network-online.target postgresql.service redis-server.service

[Service]
Type=simple
User=root
WorkingDirectory=/var/lib/silo
EnvironmentFile=/opt/silo-server.env
ExecStart=/usr/local/bin/silo
Restart=on-failure
RestartSec=5
TimeoutStopSec=120

[Install]
WantedBy=multi-user.target
EOF
systemctl enable -q --now silo-server
msg_ok "Created Service"

motd_ssh
customize
cleanup_lxc
