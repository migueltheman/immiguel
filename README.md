<p align="center"> 
  <br/>
  <a href="https://opensource.org/license/agpl-v3"><img src="https://img.shields.io/badge/License-AGPL_v3-blue.svg?color=3F51B5&style=for-the-badge&label=License&logoColor=000000&labelColor=ececec" alt="License: AGPLv3"></a>
  <a href="https://github.com/migueltheman/immiguel/actions/workflows/build-immiguel.yml">
    <img src="https://img.shields.io/github/actions/workflow/status/migueltheman/immiguel/build-immiguel.yml?branch=main&style=for-the-badge&label=Build%20Immiguel&logo=github&logoColor=000000&labelColor=ececec" alt="Build Status"/>
  </a>
  <a href="https://github.com/migueltheman/immiguel/pkgs/container/immiguel-server">
    <img src="https://img.shields.io/badge/Docker-ghcr.io-blue?style=for-the-badge&logo=docker&logoColor=000000&labelColor=ececec" alt="Docker Image"/>
  </a>
  <br/>
  <br/>
</p>

<p align="center">
  <a href="#">
    <img src="design/immiguel-logo.svg" width="160" alt="Immiguel Logo">
  </a>
</p>
<h1 align="center">Immiguel</h1>
<h3 align="center">High performance self-hosted photo and video management solution with native chunked uploads</h3>
<br/>
<a href="https://immich.app">
<img src="design/immich-screenshots.png" title="Main Screenshot">
</a>
<br/>

> [!NOTE]
> **Immiguel** is a dedicated fork of [Immich](https://github.com/immich-app/immich) built to seamlessly bypass Cloudflare Free's 100&nbsp;MB reverse-proxy request limit via native **chunked uploads (50&nbsp;MB chunks)** across Server, Web, and Android.

> [!IMPORTANT]
> - **Chunked Uploads**: Files larger than 50&nbsp;MB are sliced and uploaded incrementally with pause/resume capabilities, preventing `HTTP 413 (Payload Too Large)` errors behind Cloudflare.
> - **Android Focused**: iOS support and related dependencies have been cleanly removed to streamline builds and maintenance.
> - **Ready-to-use Docker Image**: Available at `ghcr.io/migueltheman/immiguel-server:latest`.
> - **Release APK**: Published on [GitHub Releases](https://github.com/migueltheman/immiguel/releases) (`immiguel.apk`).

> [!CAUTION]
> **Android Signing Key Rotation (Reinstall Required)**: Starting from `v2026.12.25`, the Immiguel Android APK is signed with a new release key because the previous signing keystore was lost. If you already have an older version of Immiguel installed on Android, **you must uninstall the existing app before installing the new APK** (Android will reject an in-place update due to the signature mismatch). Your photos and data on the Immiguel server are not affected.

> [!WARNING]
> ⚠️ Always follow the [3-2-1](https://www.backblaze.com/blog/the-3-2-1-backup-strategy/) backup plan for your precious photos and videos!

## Quick Start (Docker Compose)

Running Immiguel is a 100% drop-in replacement for official Immich. You use the standard official Immich stack and **only swap the server image**:

```yaml
#
# Immiguel Stack (Drop-in replacement for official Immich)
# Only the server image is changed to Immiguel to support native chunked uploads!
#
name: immich

services:
  immich-server:
    container_name: immich_server
    image: ghcr.io/migueltheman/immiguel-server:latest # <--- Only this image is from Immiguel
    volumes:
      - ${UPLOAD_LOCATION}:/data
      - /etc/localtime:/etc/localtime:ro
    env_file:
      - .env
    ports:
      - '2283:2283'
    depends_on:
      - redis
      - database
    restart: always
    healthcheck:
      disable: false

  immich-machine-learning:
    container_name: immich_machine_learning
    image: ghcr.io/immich-app/immich-machine-learning:${IMMICH_VERSION:-release} # Official Immich ML
    volumes:
      - model-cache:/cache
    env_file:
      - .env
    restart: always
    healthcheck:
      disable: false

  redis:
    container_name: immich_redis
    image: docker.io/valkey/valkey:9
    healthcheck:
      test: redis-cli ping | grep -q PONG || exit 1
    restart: always

  database:
    container_name: immich_postgres
    image: ghcr.io/immich-app/postgres:14-vectorchord0.4.3-pgvectors0.2.0 # Official Immich DB
    environment:
      POSTGRES_PASSWORD: ${DB_PASSWORD}
      POSTGRES_USER: ${DB_USERNAME}
      POSTGRES_DB: ${DB_DATABASE_NAME}
      POSTGRES_INITDB_ARGS: '--data-checksums'
    volumes:
      - ${DB_DATA_LOCATION}:/var/lib/postgresql/data
    shm_size: 128mb
    restart: always
    healthcheck:
      disable: false

volumes:
  model-cache:
```

### Migration from Official Immich
If you already have official Immich running, you do **not** need to recreate your database or change your volumes. Simply change the `immich-server` image in your existing `docker-compose.yml`:
```diff
- image: ghcr.io/immich-app/immich-server:${IMMICH_VERSION:-release}
+ image: ghcr.io/migueltheman/immiguel-server:latest
```
And apply the change:
```bash
docker compose up -d
```
All migrations, database tables, machine learning models, and Redis stay 100% compatible. You can revert back to official Immich at any time with zero manual database intervention.

See [docker/docker-compose.yml](docker/docker-compose.yml) and [docker/docker-compose.prod.yml](docker/docker-compose.prod.yml) for full deployment configurations.

## Features

| Features                                     | Mobile (Android) | Web |
| :------------------------------------------- | :--------------: | :-: |
| **Chunked File Upload (bypasses 100 MB proxy limits)** | **Yes (50 MB chunks)** | **Yes (50 MB chunks)** |
| Upload and view videos and photos            | Yes              | Yes |
| Auto backup when the app is opened           | Yes              | N/A |
| Prevent duplication of assets                | Yes              | Yes |
| Selective album(s) for backup                | Yes              | N/A |
| Download photos and videos to local device   | Yes              | Yes |
| Multi-user support                           | Yes              | Yes |
| Album and Shared albums                      | Yes              | Yes |
| Scrubbable/draggable scrollbar               | Yes              | Yes |
| Support raw formats                          | Yes              | Yes |
| Metadata view (EXIF, map)                    | Yes              | Yes |
| Search by metadata, objects, faces, and CLIP | Yes              | Yes |
| Administrative functions (user management)   | No               | Yes |
| Background backup                            | Yes              | N/A |
| Virtual scroll                               | Yes              | Yes |
| OAuth support                                | Yes              | Yes |
| API Keys                                     | N/A              | Yes |
| LivePhoto/MotionPhoto backup and playback    | Yes              | Yes |
| Support 360 degree image display             | No               | Yes |
| User-defined storage structure               | Yes              | Yes |
| Public Sharing                               | Yes              | Yes |
| Archive and Favorites                        | Yes              | Yes |
| Global Map                                   | Yes              | Yes |
| Partner Sharing                              | Yes              | Yes |
| Facial recognition and clustering            | Yes              | Yes |
| Memories (x years ago)                       | Yes              | Yes |
| Offline support                              | Yes              | No  |
| Read-only gallery                            | Yes              | Yes |
| Stacked Photos                               | Yes              | Yes |
| Tags                                         | No               | Yes |
| Folder View                                  | Yes              | Yes |

## Upstream Links & Documentation

- [Immich Documentation](https://docs.immich.app/)
- [Immich Introduction](https://docs.immich.app/overview/introduction)
- [Immich Requirements](https://docs.immich.app/install/requirements)
- [Upstream Repository](https://github.com/immich-app/immich)
