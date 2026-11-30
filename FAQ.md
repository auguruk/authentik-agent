# FAQ: joining an Alpine device to authentik

Errors seen when running `ak-sysd domains join` on Alpine, and how to fix them.
Steps assume a root shell; prefix with `sudo` or `doas` otherwise.

## `domain name must match ^[a-zA-Z0-9][a-zA-Z0-9-]*$`

```
Error: code: 'Client specified an invalid argument', message: "domain name must match ^[a-zA-Z0-9][a-zA-Z0-9-]*$"
```

The name passed to `join` may contain only letters, digits and hyphens, and
must not start with a hyphen. Underscores and dots are rejected.

```sh
ak-sysd domains join augur_dingo ...   # rejected
ak-sysd domains join augur-dingo ...   # accepted
```

The authentik server returns this check, so the name must also match the
deployment configured in authentik.

## `socket not found`

```
Error: socket not found

Location:
    ak-platform/src/client/sysd.rs:23:17
```

`ak-sysd domains join` is a client. It talks to the `ak-sysd` daemon through
a socket in `/run/authentik`, and the daemon isn't running. Installing the
package doesn't start the service.

```sh
rc-update add ak-sysd default
rc-service ak-sysd start
rc-service ak-sysd status
ls -l /run/authentik/          # the socket should be here now
```

Then run the `join` again.

**`rc-service` says OpenRC didn't boot this system** (containers, chroots):
run the daemon by hand, with the same setup the init script does:

```sh
mkdir -p -m 0777 /run/authentik
mkdir -p /var/lib/authentik /var/log/authentik /etc/authentik/domains
ak-sysd agent >>/var/log/authentik/ak-sysd.log 2>&1 &
```

**The service starts and then stops:** the reason is in
`/var/log/authentik/ak-sysd.log`.

## `failed to get serial`

```
Error: code: 'Internal error', message: "failed to get serial"
```

This mostly happens on virtual machines. `ak-sysd` identifies the device by
its DMI serial (`/sys/class/dmi/id/product_serial`), falling back to
`/etc/machine-id`. VMs often have no DMI serial, and Alpine has no systemd to
create a machine ID.

From `authentik-sysd` 0.74.0-r1, installing or upgrading the package creates
`/etc/machine-id` if it is missing (copying `/var/lib/dbus/machine-id` when
that exists). On an older package, upgrade it, or create the ID by hand:

```sh
cat /proc/sys/kernel/random/uuid | tr -d '-' > /etc/machine-id
chmod 444 /etc/machine-id
rc-service ak-sysd restart
```

Then run the `join` again. Keep the file: authentik uses it to recognise the
device, so a new machine ID makes the device look new.

## Where to look next

* Daemon log: `/var/log/authentik/ak-sysd.log`
* Daemon status: `rc-service ak-sysd status`, or `ak version` (prints
  `System: <version>` when sysd is reachable)
* Package details and differences from upstream:
  [authentik-platform/README.md](authentik-platform/README.md)
