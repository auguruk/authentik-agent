# authentik agent for Alpine Linux

Alpine packages for the [authentik Agent](https://docs.goauthentik.io/endpoint-devices/authentik-agent/agent-deployment/linux/)
(upstream [goauthentik/platform](https://github.com/goauthentik/platform)).
They match the upstream Debian and Red Hat packages:

| Package | Contents |
| --- | --- |
| `authentik-cli` | `ak` |
| `authentik-agent` | `ak-agent` (per-user agent) |
| `authentik-sysd` | `ak-sysd` system agent, sshd `AuthorizedKeysCommand` drop-in, browser native-messaging hosts |
| `authentik-sysd-openrc` | OpenRC service for `ak-sysd` (installed automatically with OpenRC) |
| `libpam-authentik` | PAM module plus `authentik-pam-config`, which sets it up for you |
| `authentik-platform` | Meta package that installs cli, agent and sysd |

GitHub Actions builds the packages for **x86_64** and **aarch64** on every push to
`main`. It publishes them as a signed apk repository at
**https://auguruk.github.io/authentik-agent/**.

Having trouble joining a device? See the **[FAQ](FAQ.md)**.

## Use it on your machines

You need Alpine 3.15 or newer, running as root. 3.22 or newer is recommended (see
[Supported Alpine versions](#supported-alpine-versions)).

**1. Trust the signing key.** Download it, then check that its SHA-256 matches the
value below. That value also comes from [`keys/authentik-agent.rsa.pub`](keys/authentik-agent.rsa.pub)
in this repository.

```sh
wget -O /etc/apk/keys/authentik-agent.rsa.pub \
  https://auguruk.github.io/authentik-agent/authentik-agent.rsa.pub
sha256sum /etc/apk/keys/authentik-agent.rsa.pub
# f38dab779ae34ce0bc7bea3b919b9bd44384cdfb1991739d3e2d878a6fcc4e73
```

**2. Add the repository and install.**

```sh
echo "https://auguruk.github.io/authentik-agent" >> /etc/apk/repositories
apk update
apk add authentik-cli authentik-agent authentik-sysd
apk add libpam-authentik            # optional: SSH and local logins through authentik
```

**3. Start the system agent and join the device.** You can create an enrollment
token in the authentik admin UI: Endpoint Devices > Connectors > authentik Agent
connector > Enrollment Tokens.

```sh
rc-update add ak-sysd default
rc-service ak-sysd start
ak-sysd domains join <deployment_name> --authentik-url https://authentik.company
ak version                          # prints "System: <version>" when sysd is running
```

If `join` fails, see the [FAQ](FAQ.md).

**4. Optional: CLI and SSH login for a user.** Run these as that user:

```sh
ak config setup --authentik-url https://authentik.company
# headless machines: start the per-user agent yourself
rc-update --user add ak-agent default && rc-service --user ak-agent start   # OpenRC >= 0.60 (Alpine 3.22+)
# or simply run:  ak-agent
```

**Updates** arrive through the usual path: `apk update && apk upgrade`.

**Removal:** `apk del authentik-platform libpam-authentik`. This also removes
the PAM lines.

### Many machines at once

The same steps work in any provisioning tool. For example, a cloud-init
`runcmd` or an Ansible `shell` task:

```sh
set -e
wget -qO /etc/apk/keys/authentik-agent.rsa.pub https://auguruk.github.io/authentik-agent/authentik-agent.rsa.pub
echo f38dab779ae34ce0bc7bea3b919b9bd44384cdfb1991739d3e2d878a6fcc4e73\ \ /etc/apk/keys/authentik-agent.rsa.pub | sha256sum -c -
grep -qx "https://auguruk.github.io/authentik-agent" /etc/apk/repositories \
  || echo "https://auguruk.github.io/authentik-agent" >> /etc/apk/repositories
apk update && apk add authentik-cli authentik-agent authentik-sysd libpam-authentik
rc-update add ak-sysd default && rc-service ak-sysd start
```

`ak-sysd domains join` asks for the enrollment token interactively. For
unattended joins, see the upstream docs.

## Supported Alpine versions

| | Minimum | Why |
| --- | --- | --- |
| **Run** the packages | 3.15 | Tested on 3.15 to 3.24 and edge: install, `ak-sysd` start, PAM login. On 3.14 and older the binaries segfault at start. |
| **Recommended** | 3.22 | 3.22 moved PAM stacks to `/usr/lib/pam.d`, so `authentik-pam-config` can generate and update its own copies. Older releases get the line inserted into `/etc/pam.d` in place. 3.22 also has OpenRC 0.62 with user services (for `ak-agent`). Check that your release still gets Alpine security updates. |
| **Build** the packages | 3.24 | Needs Rust ≥ 1.96. Upstream pins 1.100, but the code compiles with 1.96. |

## Differences from the Debian and Red Hat packages

* **No `libnss-authentik`.** musl has no NSS, so users who log in must exist in
  `/etc/passwd`.
* **PAM is set up by `authentik-pam-config`** (the Alpine stand-in for
  `pam-auth-update`). See [authentik-platform/README.md](authentik-platform/README.md).
* **Device facts come from native sources instead of osquery**, which can't be
  built against musl. The patch covers every fact upstream collects on Linux;
  see the package README for details.
* **OpenRC** services replace the systemd units.

## Build it yourself

You need Docker. The script builds in a throwaway Alpine container and writes a
signed repository to `repo/<arch>/`.

```sh
openssl genrsa -out .build/keys/authentik-agent.rsa 4096     # or use your own key
openssl rsa -in .build/keys/authentik-agent.rsa -pubout -out keys/authentik-agent.rsa.pub
scripts/build.sh                    # optional: scripts/build.sh alpine:edge
```

A full build takes about 25 minutes on 12 cores. To try the result on a machine,
copy `repo/` over and run
`apk add --repository /path/to/repo authentik-platform` after installing the key.

## Publishing (maintainers)

* **Signing key:** the private key lives only in the `APK_SIGNING_KEY` Actions
  secret and in an offline backup. To rotate it, generate a new key pair, run
  `gh secret set APK_SIGNING_KEY < new.rsa`, commit the new
  `keys/authentik-agent.rsa.pub`, and update the SHA-256 above. Clients then
  have to fetch the new key.
* **New upstream version:** edit `pkgver` and `_commit` in
  `authentik-platform/APKBUILD`, then reset `pkgrel=0`. Update the checksums:

  ```sh
  docker run --rm -v "$PWD/authentik-platform:/p" -w /p alpine:3.24 \
    sh -c 'apk add -q abuild && abuild -F checksum'
  ```

  Make sure the musl patch still applies, then push to `main`. CI builds,
  smoke-tests, and publishes the result to GitHub Pages.
* **Packaging-only change:** bump `pkgrel` so machines pick it up with `apk upgrade`.
* **Releases:** every build that CI publishes from `main` is also tagged and
  released on GitHub. The first was `v1.0.0`; each later build raises the minor
  number (`v1.1.0`, `v1.2.0`, ...). The packages keep upstream's version
  (for example `0.74.0-r1`), which the release notes name. Each release has a
  `.tar.gz` per architecture with the signed packages and `APKINDEX`.
