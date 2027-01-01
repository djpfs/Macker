# GUI features

## Navigation

The main window uses a dark rail for Dashboard, Containers, Images, Volumes,
Networks, Compose, Builds, and Activity. Theme switching (System / Light / Dark)
lives at the bottom of the rail. There is no separate Settings page.

## Runtime and storage

The Dashboard shows whether `apple/container` is installed and running, with
Check and Install/Upgrade actions. Storage usage and cleanup (prune images,
delete the build cache, full cleanup) are on the same page.

Install CLI, install the app in `/Applications`, refresh interval, menu bar
visibility, and Open at login are in the **Runtime** menu.

## Menu bar

The menu bar extra shows customizable metrics (CPU, memory, container counts,
etc.) with per-container quick actions. Configure which metrics appear and
their order from the extra's **Customize menu bar** action. The menu bar also
includes an **Open Macker** action that focuses the existing window instead of
spawning a new instance.

## Storage & cleanup

The native runtime stores each image as a full ext4 snapshot (no layer
deduplication like Docker's overlay2), so storage can grow quickly. Macker
provides:

- **GUI:** Dashboard → Storage — disk usage, prune unused images, prune all
  images, delete the buildkit builder, and full cleanup.
- **CLI:** `docker system prune [-a] [--builder]` — `--builder` also deletes
  the buildkit builder (frees the build cache).
