#!/bin/sh
# Build the authentik Alpine packages inside a throwaway Alpine container.
#
#   scripts/build.sh [ALPINE_IMAGE]        default: alpine:3.24
#
# Needs Docker. Output: repo/<arch>/*.apk + APKINDEX.tar.gz, signed with the key
# given in one of:
#   APK_SIGNING_KEY       the private key itself (PEM), e.g. from a CI secret
#   APK_SIGNING_KEY_FILE  path to the private key (default .build/keys/authentik-agent.rsa)
# The key's public half must be keys/authentik-agent.rsa.pub, because apk
# finds the verifying key by file name.
set -eu

top=$(cd "$(dirname "$0")/.." && pwd)
image=${1:-alpine:3.24}
work="$top/.build"
mkdir -p "$work/keys" "$top/repo"

key="$work/keys/authentik-agent.rsa"
if [ -n "${APK_SIGNING_KEY:-}" ]; then
	umask 077
	printf '%s\n' "$APK_SIGNING_KEY" > "$key"
elif [ -n "${APK_SIGNING_KEY_FILE:-}" ]; then
	cp "$APK_SIGNING_KEY_FILE" "$key"
fi
[ -f "$key" ] || { echo "no signing key: set APK_SIGNING_KEY or APK_SIGNING_KEY_FILE" >&2; exit 1; }
chmod 600 "$key"

docker run --rm \
	-v "$top/authentik-platform:/src:ro" \
	-v "$top/keys:/pubkeys:ro" \
	-v "$work:/work" \
	-v "$top/repo:/repo" \
	-e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
	"$image" sh -euc '
		apk add -q alpine-sdk sudo
		adduser -D -h /work/home builder 2>/dev/null || adduser -D builder
		addgroup builder abuild
		echo "builder ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/builder
		cp /pubkeys/authentik-agent.rsa.pub /etc/apk/keys/
		mkdir -p /work/home/.abuild /work/pkg/authentik-platform
		rm -rf /work/pkg/authentik-platform && cp -r /src /work/pkg/authentik-platform
		cp /work/keys/authentik-agent.rsa /work/home/.abuild/authentik-agent.rsa
		cp /pubkeys/authentik-agent.rsa.pub /work/home/.abuild/
		printf "PACKAGER_PRIVKEY=/work/home/.abuild/authentik-agent.rsa\nREPODEST=/repo\n" \
			> /work/home/.abuild/abuild.conf
		chown -R builder /work /repo
		su builder -c "HOME=/work/home; cd /work/pkg/authentik-platform && abuild -r"
		chown -R "$HOST_UID:$HOST_GID" /work /repo
	'

# abuild names the output directory after the source folder's parent ("pkg").
if [ -d "$top/repo/pkg" ]; then
	for d in "$top"/repo/pkg/*; do
		rm -rf "$top/repo/$(basename "$d")"
		mv "$d" "$top/repo/"
	done
	rmdir "$top/repo/pkg"
fi
ls -l "$top"/repo/*/
