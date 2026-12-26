#!/bin/bash
# The version number is set at build time (tools/stamp_version.sh, #435), so a PR
# writes none. This does nothing; it stays because sessions still run it under an
# older rule.
echo "Nothing to do: the version number is set at build time (#435), so there is nothing to commit."
exit 0
