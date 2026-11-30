# authentik Platform agent for Alpine Linux

An `APKBUILD` for the authentik Agent (goauthentik/platform v0.74.0). It
produces the same packages as the upstream Debian and Red Hat repositories at
<https://docs.goauthentik.io/endpoint-devices/authentik-agent/agent-deployment/linux/>.

| Package | Contents |
| --- | --- |
| `authentik-cli` | `ak` |
| `authentik-agent` | `ak-agent`, polkit policy, OpenRC user service |
| `authentik-sysd` | `ak-sysd`, `ak-browser-support`, `/etc/authentik/config.json`, sshd `AuthorizedKeysCommand` drop-in, browser native-messaging hosts |
| `authentik-sysd-openrc` | `/etc/init.d/ak-sysd`, `/etc/conf.d/ak-sysd` (installed automatically with openrc) |
| `libpam-authentik` | `/usr/lib/security/pam_authentik.so` |
| `authentik-platform` | Meta package that installs `authentik-cli`, `authentik-agent` and `authentik-sysd` |
| `*-{bash,zsh,fish}-completion` | Shell completions |

## Build and install

See the [top-level README](../README.md): it covers installing from the
published repository, building with `scripts/build.sh`, and the supported
Alpine versions.

## Differences from the Debian and Red Hat packages

* **No `libnss-authentik`.** musl has no NSS, so the module can't be loaded.
  Users who log in over SSH or PAM must already exist in `/etc/passwd`.
* **PAM is configured by `authentik-pam-config`, the Alpine stand-in for
  `pam-auth-update`.** Installing `libpam-authentik` adds `pam_authentik.so`
  above `pam_unix.so` in `/etc/pam.d/base-auth` and
  `/etc/pam.d/base-session-noninteractive`. Those two files cover login, sshd,
  su and other. When a file is missing, the tool generates it from
  `/usr/lib/pam.d`. An apk trigger regenerates it whenever linux-pam updates the
  vendor copy, unless you've edited it. A file you already maintain only gets
  the one marked line inserted. Removing the package takes the lines out again.
  `authentik-pam-config status|enable|disable` shows or changes the setup.
  `disable` also opts out, so upgrades won't re-enable it. Local password
  logins keep working when sysd is stopped or not joined.
* **Device facts come from native sources instead of osquery.** osquery can't
  be built against musl. `0001-facts-native-fallback-on-musl.patch` drops it on
  musl targets and answers the same queries from `/sys/class/dmi`, sysinfo,
  `/etc/os-release`, `/etc/passwd`, `/etc/group`, `/etc/resolv.conf`,
  `/proc/mounts`, `/proc/net/route`, `/proc/<pid>` and `/sys/class/block`. The
  device serial is DMI `product_serial`, or `/etc/machine-id` when that is empty,
  the same fallback upstream uses. Alpine has no systemd to create
  `/etc/machine-id`, so the `authentik-sysd` install and upgrade scripts create
  it when it is missing, reusing `/var/lib/dbus/machine-id` if present.
  * Disk encryption: dm-crypt ciphers are read from device-mapper
    (`DM_TABLE_STATUS`), like libcryptsetup, so a `cipher_null` mapping counts
    as unencrypted, as upstream intends. LVM on LUKS is followed through
    `slaves`. The key in the table is never copied out, and the buffer is wiped.
  * Filesystem labels come from udev's `/dev/disk/by-label` when it exists,
    otherwise from `blkid` (busybox's applet is always present).
  * Device-mapper nodes created without udev (real nodes in `/dev/mapper`,
    not symlinks) are matched by device number. Upstream misses those, even
    on glibc.
* **OpenRC replaces systemd.** `ak-sysd` runs under `supervise-daemon`, and
  `start_pre` creates `/run/authentik` with mode 0777, the same as upstream's
  `RuntimeDirectoryMode`. Automatic agent start for GUI logins uses
  `loginctl`/logind, so it needs `elogind`.
* **No `authentik-agent-desktop`.** Upstream's docs don't use it either.
