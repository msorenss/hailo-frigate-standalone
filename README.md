# Standalone Hailo-10H Frigate + VLM on Raspberry Pi 5

This repo is a standalone Docker Compose scaffold for running these workloads on a Raspberry Pi 5 with a Hailo-10H AI accelerator:

- Frigate 0.18.3 stable with separate `hailo8l` and `hailo10h` detector plugins.
- Hailo VLM Chat as a separate web/API service.
- MQTT integration back to Home Assistant running on another machine.

It is based on research from:

- https://community.hailo.ai/t/hailo-10h-on-home-assistant-edge-ai-home-automation/19082
- https://github.com/mikehailodev/frigate-hass-addons-h10
- https://github.com/mikehailodev/hailo-vlm-addon

## Credits

This standalone project builds on community work by [mikehailodev/frigate-hass-addons-h10](https://github.com/mikehailodev/frigate-hass-addons-h10), [mikehailodev/hailo-vlm-addon](https://github.com/mikehailodev/hailo-vlm-addon), and the upstream [Frigate](https://github.com/blakeblackshear/frigate) project.

See [LICENSES.md](LICENSES.md) for attribution and licensing notes.

## Target Architecture

```text
Cameras -> Raspberry Pi 5 + Hailo-10H
             |-- Frigate H10 container -> MQTT -> Home Assistant host
             |-- Hailo VLM Chat container -> http://<pi>:8099
```

The image now exposes both `hailo8l` and `hailo10h` detector types. Use `hailo10h` on Hailo-10H hardware and keep `hailo8l` for Hailo-8L systems.

## Current Tested State

The Frigate 0.18.3 ARM64 image with HailoRT 5.5.0 was verified on 2026-12-06 on the local Raspberry Pi 5: it reports `0.18.3-a19e23a`, includes HailoRT `5.5.0`, imports both detector plugins, reaches Docker `healthy`, and runs live inference on three cameras with the `hailo10h` detector (about 37 ms inference). Simultaneous Frigate/VLM operation was not re-tested.

The host was upgraded to HailoRT 5.5.0 on 2026-12-06. The host runtime, PCIe driver (`h10-hailort-pcie-driver`, file `hailort-pcie-driver_5.5.0_all.deb`) and Hailo-10H firmware report 5.5.0. A reboot was required to load the new device firmware. Hosts must upgrade the PCIe driver and firmware to 5.5.0 before using this image; [scripts/upgrade-host-hailort.sh](scripts/upgrade-host-hailort.sh) stops Frigate, backs up its config and database, and installs both packages.

Earlier releases: Frigate 0.18.2 with HailoRT 5.4.0 was verified on 2026-10-23 (`0.18.2-cfa08c5`). The host ran HailoRT 5.4.0 from 2026-09-27.

The following records the earlier 5.3.0 release validation.

This scaffold has been built and smoke-tested on a Raspberry Pi 5 running Debian/Raspberry Pi OS Trixie with HailoRT 5.3.0 and a Hailo-10H device exposed as `/dev/h1x-0`.

Verified for 0.18.0 in the local Frigate build:

- ARM64 image builds from `ghcr.io/blakeblackshear/frigate:0.18.0-standard-arm64` and reports Frigate `0.18.0-77a66e7`.
- Both detector plugins import and register successfully.
- The installed Python HailoRT package is `5.3.0`.
- HailoRT CLI `5.3.0` identifies the host accelerator as `HAILO10H`, with firmware `5.3.0`.
- The example configuration migrates to `0.18-0` and passes Frigate validation.
- Docker Compose configuration validation passes.
- An isolated startup test with no cameras reaches Docker `healthy` status and serves `0.18.0-77a66e7` from `/api/version`.

The VLM image is unchanged and was not rebuilt for this release.

Camera inference and simultaneous Frigate/VLM operation were not re-tested for 0.18.0. The earlier VLM smoke test reported `hailo_available=true` and `hailo_device=true` on port `8099`.

Back up `config/frigate/config.yml` and `frigate.db` before starting this image against an existing Frigate data directory so upstream config and database migrations can be rolled back if needed.

## Frigate 0.18.3 Upgrade Notes

This image uses the upstream stable `v0.18.3` release. For an existing local build, update `FRIGATE_IMAGE` in `.env` to `ghcr.io/blakeblackshear/frigate:0.18.3-standard-arm64` before rebuilding; `.env` overrides the Compose default.

The 0.18 upgrade still includes breaking changes that may require attention after the automatic configuration migration:

- FFmpeg is now version 8. Update go2rtc hardware-accelerated transcode settings if applicable.
- Snapshot files are clean WebP images; annotated JPEG files and `snapshots.clean_copy` are no longer stored on disk.
- Zones and masks now use `enabled` and `friendly_name` fields.
- The `genai` configuration supports multiple providers and roles.
- `sync_recordings`, `timelapse_args`, `ui.date_format`, and `ui.time_format` have been removed.

Review the upstream [Frigate 0.18.3 release notes](https://github.com/blakeblackshear/frigate/releases/tag/v0.18.3) and take a backup before upgrading a production installation.

The VLM service still needs a real camera source and a VLM HEF model before it can do useful image-language inference.

## Docker Hub Image

A prebuilt Frigate image from this repo is published on Docker Hub:

- Repository: `msorenss79/hailo-frigate-h10`
- Tags: `0.18.3`, `0.18.3-hailort5.5.0`, `0.18.2`, `0.18.0-hailort5.4.0`, `0.18.0`, `latest`, `0.18.0-rc2`, `0.18.0-rc1`, `0.18.0-beta3`, `0.18.0-beta2`, `0.18.0-beta1`, `0.17.2`, `local`
- Link: https://hub.docker.com/r/msorenss79/hailo-frigate-h10

The `latest`, `0.18.3`, and `0.18.3-hailort5.5.0` tags use HailoRT 5.5.0 and require a host PCIe driver and device firmware at 5.5.0. The `0.18.2` and `0.18.0` tags use HailoRT 5.4.0 and need host driver and firmware 5.4.0. Use the versioned tag to pin a release, or `0.17.2` if you need the previous stable Frigate release.

Pull it with:

```bash
docker pull msorenss79/hailo-frigate-h10:0.18.3
```

If you use the published image instead of a local build, update the Frigate service image reference accordingly in your Compose file. Prefer the versioned tag so Compose does not rely on mutable `latest` cache behavior:

```yaml
frigate:
   image: msorenss79/hailo-frigate-h10:0.18.3
   pull_policy: always
   platform: linux/arm64
```

The published image is built for Raspberry Pi / ARM64 hosts with Hailo-10H hardware.

## Quick Start

1. Prepare the Pi host with Raspberry Pi OS Trixie 64-bit and a working Hailo-10H driver/runtime. See [docs/host-setup.md](docs/host-setup.md).
2. Copy the editable local configuration files:

```bash
cp .env.example .env
cp config/frigate/config.yml.example config/frigate/config.yml
cp config/vlm/options.json.example config/vlm/options.json
```

3. Place the required HailoRT package files in the service package directories:
   - `services/frigate-h10/packages/`: `hailort_5.5.0_arm64.deb` and `hailort-5.5.0-cp311-cp311-linux_aarch64.whl`
   - `services/hailo-vlm/packages/`: `hailort_5.5.0_arm64.deb` and `hailort-5.5.0-cp313-cp313-linux_aarch64.whl`
4. Adjust `.env`, `config/frigate/config.yml`, and `config/vlm/options.json`. These local files are ignored by git. Put camera credentials only in `.env`.
5. Place a Hailo-10H VLM HEF model, for example `Qwen2-VL-2B-Instruct.hef`, in `models/vlm/`. See [docs/vlm.md](docs/vlm.md).
6. Run the checks:

```bash
make check-host
make check-packages
```

7. Build and start:

```bash
make build
make up
make logs
```

Frigate will be available on `http://<pi>:5000` by default. Hailo VLM Chat will be available on `http://<pi>:8099`.

## Camera Configuration

Copy [config/frigate/config.yml.example](config/frigate/config.yml.example) to `config/frigate/config.yml` and adjust it for your camera. The generated `config/frigate/config.yml` is ignored by git. The RTSP URL is read from the `FRIGATE_CAMERA_RTSP_URL` environment variable so credentials stay in `.env`.

```yaml
cameras:
   camera_1:
      enabled: true
      ffmpeg:
         inputs:
            - path: "{FRIGATE_CAMERA_RTSP_URL}"
               roles:
                  - detect
                  - record
      detect:
         enabled: true
         width: 1280
         height: 720
         fps: 5
```

Set the actual URL in `.env`:

```dotenv
FRIGATE_CAMERA_RTSP_URL=rtsp://<url-encoded-user>:<url-encoded-password>@<camera-ip>:554/<stream>
```

If your username or password contains special URL characters, URL-encode them before putting them in the RTSP URL. For example, `@` becomes `%40`. Set `detect.width` and `detect.height` to match the stream you use.

Useful common RTSP paths to try if the current one fails:

```text
/stream1
/stream2
/live/ch0
/live/ch1
/h264Preview_01_main
/h264Preview_01_sub
```

Example retention for a one-camera setup:

```yaml
record:
   enabled: true
   detections:
      pre_capture: 5
      post_capture: 5
      retain:
         days: 1
         mode: active_objects

snapshots:
   enabled: true
   timestamp: true
   bounding_box: true
   crop: false
   retain:
      default: 1
      objects:
         person: 1
         car: 1
```

After changing `.env`, recreate Frigate so Compose injects the new environment variable:

```bash
sudo docker compose --env-file .env -f compose.yaml up -d --force-recreate frigate-h10
```

Then check:

```bash
curl http://127.0.0.1:5000/api/version
sudo docker compose --env-file .env -f compose.yaml ps frigate-h10
```

## Hailo Frigate Details

Use `hailo10h` on Hailo-10H hardware:

```yaml
detectors:
   hailo10h:
      type: hailo10h
      device: PCIe
```

The image now keeps the upstream `hailo8l` detector for Hailo-8L systems and generates a separate `hailo10h` detector plugin for Hailo-10H systems during the Docker build.

The patch does three concrete things:

- It preserves the upstream `hailo8l` detector type instead of overloading it for Hailo-10H.
- It generates a sibling `hailo10h` detector plugin that registers as its own Frigate detector type.
- It sets `params.group_id = "SHARED"` in both Hailo detector plugins so Frigate and VLM can use the accelerator at the same time.

The Frigate image also removes the old `/usr/local/bin/hailortcli` from the upstream base image and links it to the HailoRT 5.5.0 CLI installed from the local `.deb`. Verify with:

```bash
sudo docker exec frigate-h10 sh -c 'hailortcli --version && hailortcli fw-control identify'
```

Expected output includes `HailoRT-CLI version 5.5.0` and `Device Architecture: HAILO10H`.

## Required HailoRT Packages

The Dockerfiles expect these files across the two service package directories:

```text
hailort_5.5.0_arm64.deb
hailort-5.5.0-cp311-cp311-linux_aarch64.whl
hailort-5.5.0-cp313-cp313-linux_aarch64.whl
```

They are not committed here. Copy the `.deb` into both service package folders, the `cp311` wheel into the Frigate package folder, and the `cp313` wheel into the VLM package folder. This keeps the repo small and avoids bundling licensed binary artifacts.

## Important Files

- [compose.yaml](compose.yaml) - Docker Compose deployment for both services.
- [services/frigate-h10/Dockerfile](services/frigate-h10/Dockerfile) - Frigate image with HailoRT 5.5.0 package replacement.
- [services/frigate-h10/hailo10h_patch.py](services/frigate-h10/hailo10h_patch.py) - Build-time patch script that preserves `hailo8l`, creates `hailo10h`, and enables shared Hailo access.
- [services/hailo-vlm/Dockerfile](services/hailo-vlm/Dockerfile) - VLM image that pulls the upstream app files at build time.
- [config/frigate/config.yml.example](config/frigate/config.yml.example) - Frigate config template.
- [config/vlm/options.json.example](config/vlm/options.json.example) - VLM options template.

## Notes

The first milestone is to reproduce the community add-on runtime outside Home Assistant Supervisor. After that works, upgrading Frigate or HailoRT should be handled separately and tested carefully.
