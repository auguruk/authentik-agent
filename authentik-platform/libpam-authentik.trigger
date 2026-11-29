#!/bin/sh
# linux-pam updated /usr/lib/pam.d: regenerate the /etc/pam.d copies we own.
authentik-pam-config refresh || true
exit 0
