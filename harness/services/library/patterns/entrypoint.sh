#!/bin/sh
# Overwrites automanic in the current working folder with the image's copy of
# the pattern library, then exits.
set -eu

# What can't be an earlier copy of the library is left alone: a file, a link
# or a git checkout that happens to have the name.
if [ -L automanic ] || [ -e automanic/.git ] || { [ -e automanic ] && [ ! -d automanic ]; }; then
    echo "! ${PWD}/automanic is a file, a link or a git checkout; leaving it alone" >&2
    exit 1
fi

echo ". unpacking the pattern library to ${PWD}/automanic"

# Emptied in place rather than removed, so patterns the library dropped are
# gone and containers already mounting the folder see the new copy.
mkdir -p automanic
find automanic -mindepth 1 -delete
tar -xzf /usr/local/share/automanic.tgz --no-same-owner

# Root's files go to the owner of the folder they're in, like the user of a
# bind mount. Any other user, as in most pods, already owns what it wrote.
if [ "$(id -u)" = "0" ]; then
    uid="$(stat -c %u .)"
    gid="$(stat -c %g .)"
    find automanic \( ! -user "${uid}" -o ! -group "${gid}" \) -exec chown "${uid}:${gid}" {} +
fi

echo ". unpacked successfully"
