#!/bin/bash
# Runs a command until it works, five times at most. Apple's servers sometimes need a second try, and
# so do disk images on a busy Mac.
#
#   packaging/again.sh codesign --timestamp ...
for pause in 5 15 30 60; do
  "$@" && exit
  echo "That failed. Trying again in $pause seconds." >&2
  sleep "$pause"
done
exec "$@"
