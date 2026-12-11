# Silo Server for Proxmox VE

An unofficial script that installs [Silo](https://siloserver.org/), a self-hosted media server, in a Proxmox LXC container. It runs on the [community-scripts](https://github.com/community-scripts) engine but is not part of that project or of Silo.

> **Untested:** this script has not yet been run on a Proxmox host.

## Install

Run this in the Proxmox VE host shell:

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/Dimtar/silo-server-proxmox/main/ct/silo-server.sh)"
```

Then open `http://<container-ip>:8090` and create the administrator straight away. Until you do, anyone who can reach the port can complete the setup.

## What you get

- Unprivileged Debian 13 container, without Docker
- Silo built from the upstream `main` branch, since it has no releases yet
- Silo's own FFmpeg build, PostgreSQL 18 with pgvector, and Redis
- GPU passthrough enabled by default

The defaults are 4 cores, 8 GB RAM and a 32 GB disk. These are estimates, not measurements.

| Port | Use |
|---|---|
| 8090 | Web interface |
| 8096 | Jellyfin-compatible apps |
| 13378 | Audiobookshelf-compatible apps |

| Path | Contents |
|---|---|
| `/opt/silo-server.env` | Settings and `SECRET_KEY` |
| `/var/lib/silo` | Artwork, plugins and transcodes |
| `/opt/silo-server` | Source and build, replaced on update |

Back up `SECRET_KEY` separately from the database. Without it, stored API keys and other encrypted secrets cannot be recovered.

## Add your media

On the Proxmox host, mount your media folder into the container, then add `/mnt/media` as a library in Silo:

```bash
pct set <CTID> -mp0 /path/on/host,mp=/mnt/media
```

The container is unprivileged, so the files must be readable by its mapped users.

## Update

Run `update` inside the container. This installs the latest commit on Silo's `main` branch.

If a build fails, the installed version keeps running, but the next update reports nothing new. Run `rm ~/.silo-server` inside the container, then `update` again.

## License

MIT. See [LICENSE](LICENSE).
