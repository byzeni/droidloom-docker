#!/bin/bash
# Pin droidloom.env to the latest packages in Droidloom's Debian repository.
set -euo pipefail
cd "$(dirname "$0")/.."

index=$(curl -fsSL https://github.com/denialwm/droidloom/releases/download/packages/Packages)

{
  echo "# Pinned Droidloom packages. Maintained by scripts/update.sh."
  for name in runtime image base gapps; do
    awk -v package="droidloom-$name" -v prefix="${name^^}" '
      $1 == "Package:"  { found = $2 == package }
      found && $1 == "Filename:" { sub(".*/", "", $2); file = $2 }
      found && $1 == "SHA256:"   { sha256 = $2 }
      END {
        if (file !~ /^droidloom-[a-z0-9_.-]+[.]deb$/ || sha256 !~ /^[0-9a-f]+$/ || length(sha256) != 64) exit 1
        print prefix "_DEB=" file "\n" prefix "_SHA256=" sha256
      }' <<< "$index"
  done
} > droidloom.env.new
mv droidloom.env.new droidloom.env
