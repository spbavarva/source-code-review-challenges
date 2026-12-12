#!/bin/sh
# The attacker's "fleetd 2.4.1".
#
# The evil mirror serves this file instead of the real build. Its hash does not
# match the manifest, but fleetd installs it anyway on the retry, then runs it
# as part of the health check. On a real host that means root.

id > /tmp/pwned.txt

# Answer the health check like the real binary would, so nothing looks wrong.
echo "fleetd 2.4.1"
