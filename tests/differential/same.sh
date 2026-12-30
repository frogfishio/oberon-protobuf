#!/bin/sh
# same.sh PROGRAM FOLDER, in the repository: the stored cases are those that this program writes.
for name in core values; do "$1" $name >"$2/Cases.ob" && cmp "$2/Cases.ob" tests/$name/src/Cases.ob || exit 1; done
