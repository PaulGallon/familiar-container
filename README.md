<img src="assets/icon.svg" width="64" height="64" alt="">

# familiar-docker

An unofficial Linux amd64 image of [Familiar](https://github.com/AidanZealley/familiar).

**Keep Familiar private.** Anyone who can reach it can control the assistant and its tools.
Use a trusted machine and avoid sharing its Docker network with untrusted containers.

```sh
docker run -d --name familiar --restart unless-stopped \
  -p 127.0.0.1:4317:4317 -v familiar-data:/data \
  ghcr.io/paulgallon/familiar-docker:latest
```

Open http://127.0.0.1:4317 and connect your provider. Private packages require
a GHCR login with package read access. Preserve the volume when replacing the
container and back it up before upgrades. The optional Computers feature
requires Docker access and is unavailable in this configuration.

## Publishing

GitHub Actions checks upstream every 30 minutes for releases and prereleases
published since this repository was created. Each gets its upstream tag.
The current stable release also gets `latest` and is rebuilt on every push
to `main` or manual run. Version tags can therefore change. Pin an image
digest for reproducible deployments.

The workflow verifies the archive against GitHub's SHA-256 digest, builds
the image and checks the web UI before pushing with the built-in GitHub
token. Keep the `release-*` and `stable-*` tags for tracking successful
publishes. Failed builds retry on the next poll. Check the Actions tab
for failures if upstream changes its archive format or Node requirements.
