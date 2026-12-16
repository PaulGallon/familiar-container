<img src="assets/icon.svg" width="64" height="64" alt="">

# familiar-container

An unofficial Linux image of [Familiar](https://github.com/AidanZealley/familiar) for AMD64 and ARM64.

**Keep Familiar private.** Anyone who can reach it can control the assistant and its tools.
Use a trusted machine and avoid sharing its Docker network with untrusted containers.

## Standalone Docker

```sh
docker run -d --name familiar --restart unless-stopped \
  -p 127.0.0.1:4317:4317 -v familiar-data:/data \
  ghcr.io/paulgallon/familiar:latest
```

Open http://127.0.0.1:4317 and connect your provider. Private packages require
a GHCR login with package read access. Preserve the volume when replacing the
container and back it up before upgrades. The optional Computers feature
requires Docker access and is unavailable in this configuration.

## Docker Compose

Run `docker compose up -d` for standalone mode. Without a daemon, Familiar
logs a Computers sync warning at startup. The UI still works. To enable
Computers, use the override from the same directory.

```sh
docker compose -f compose.yaml -f compose.dind.yaml up -d --wait
docker compose -f compose.yaml -f compose.dind.yaml exec familiar docker info
```

The override adds a privileged sidecar running a rootless Docker engine.
Only the UI is published on host loopback. Docker uses mutual TLS on the
Compose network. Neither container mounts the host Docker socket. Use a
trusted Linux host with user namespaces enabled. Privileged containers
weaken host isolation.

Use both files for subsequent commands, including `down`. Omit `-v` to
preserve the data and engine volumes. Both Compose modes share a data
volume. Standalone `docker run` uses a separate volume. Set `FAMILIAR_IMAGE`
to override the Compose image.

## Kubernetes

Use Helm 3.8+ and Kubernetes 1.29+ with Linux AMD64 or ARM64 nodes and a default storage
class, or set `storageClassName`. For private images, create a registry
secret in the target namespace and add `--set 'imagePullSecrets[0].name=ghcr'`.
Choose one installation command. For a local checkout, replace the OCI
reference and version flag with `./charts/familiar`.

```sh
# Without Computers
helm upgrade --install familiar oci://ghcr.io/paulgallon/charts/familiar --version 0.2.0

# Rootless Docker sidecar (needs native sidecars and privileged Pods)
helm upgrade --install familiar oci://ghcr.io/paulgallon/charts/familiar --version 0.2.0 --set docker.mode=dind

# Dedicated external Docker engine with mutual TLS
kubectl create secret generic familiar-client --from-file=ca.pem --from-file=cert.pem --from-file=key.pem
helm upgrade --install familiar oci://ghcr.io/paulgallon/charts/familiar --version 0.2.0 --set docker.mode=external \
  --set docker.host=tcp://engine.example.com:2376 --set docker.tlsSecret=familiar-client
```

You can also install the public GitHub release archive without a registry login.

```sh
helm upgrade --install familiar https://github.com/PaulGallon/familiar-container/releases/download/chart-0.2.0/familiar-0.2.0.tgz
```

Client certificates grant control over the external engine. Its server
certificate must cover the configured hostname. For either Computers mode,
verify connectivity with `kubectl exec deployment/familiar -c familiar -- docker info`.

Open the UI using `kubectl port-forward service/familiar 4317:4317`.
The chart creates a ClusterIP service and denies inbound Pod traffic by
default. Use a network plugin that enforces NetworkPolicy and check for
other policies granting access. Without enforcement, other workloads may
reach the unauthenticated UI.

The chart runs one replica and stops it before upgrades. The data claim
(5 GiB) and optional engine claim (20 GiB) survive uninstall. Reuse the
release name and namespace to reconnect them. Use storage supporting
UID/GID 1000 writes and rootless Docker for the engine. Adjust
`resources`, `docker.resources` and storage settings in
[values.yaml](charts/familiar/values.yaml). Nested workloads share the
engine's resource limits. To refresh a mutable image tag without changing
the chart, run `kubectl rollout restart deployment/familiar`.

## Publishing

Chart releases are versioned independently of Familiar. Bump `version` in
`charts/familiar/Chart.yaml` alongside chart changes and update the examples
above. On pushes to `main`, the chart workflow publishes changed charts to
GHCR and GitHub Releases. The workflow rejects changes to published versions.


GitHub Actions checks upstream every 30 minutes for releases and prereleases
published since this repository was created. Each gets its upstream tag.
The current stable release also gets `latest` and is rebuilt on every push
to `main` or manual run. Version tags can therefore change. Pin an image
digest for reproducible deployments.

The workflow verifies the archive against GitHub's SHA-256 digest, builds both images
and tests the Docker CLI and web UI on both architectures (ARM64 via QEMU),
then publishes a single multi-platform image. Docker selects the matching
architecture automatically. Keep the `release-*` and `stable-*` tags for tracking successful
publishes. Failed builds retry on the next poll. Check the Actions tab
for failures if upstream changes its archive format or Node requirements.

## Licence

The container packaging by Paul Gallon and upstream Familiar by Aidan Zealley
are both distributed under the [MIT licence](LICENSE).
