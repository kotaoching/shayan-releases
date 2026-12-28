#!/bin/sh
# Fetches a version of this product, the Host or the Relay, from its update source and runs its own
# installer (architecture appendix Q.18; the Web is installed by hand, by its guide):
#   fetch.sh [--version <version>] [--source <source>] [--unpack <dir>] [the product's options]
# Each package has it, with its product written in when it was packed; the release site's copy (a
# version's install.sh, and the latest's, the product's) has the site's address too, and is a first
# install:
#   curl -fsSL <where latest is>/install.sh | sh -s -- [the product's options]
# An update is the installed version's copy: shayan update, shayan-relay update.
#
# The source is the product's place on a release site, <site>/<product>: latest and install.sh are in
# it, and a version's files are beside it, in <site>/<product>-v<version>/. On GitHub the site is a
# repository's <repository>/releases/download: a version's files are the assets of its release, which does
# not change once it is out, and latest and install.sh are the repository's files, <product>/latest and
# <product>/install.sh. --source; else UPDATE_SOURCE in the product's configuration; else, a first
# install, the release site's. Without --version, latest, and only when nothing is installed or it is
# newer than what is; with it, that version, older or the same too. The package, as the source gives it
# over https; unpacked; then its install.sh, by bash, with the rest of the options and
# --update-source <the source>.
set -eu
PRODUCT='relay'
SITE='https://github.com/kotaoching/shayan-releases/releases/download'

say() { printf '%s\n' "$*"; }
no() {
  printf 'shayan %s: %s\n' "$PRODUCT" "$*" >&2
  exit 1
}
usage() {
  printf 'shayan %s: %s\nusage: fetch.sh [--version <version>] [--source <https address or directory>] [--unpack <dir>] [the %s'"'"'s options]\n' "$PRODUCT" "$1" "$PRODUCT" >&2
  exit 2
}
# X.Y.Z, numbers only: two dots, no more.
is_version() {
  case $1 in *[!0-9.]* | .* | *. | *..* | "") return 1 ;; esac
  y=${1#*.}
  z=${y#*.}
  [ "$y" != "$1" ] && [ "$z" != "$y" ] && case $z in *.*) false ;; esac
}
# Whether version $1 is newer than $2, a number at a time (semver, X.Y.Z).
newer() {
  a=$1 b=$2
  for _ in 1 2 3; do
    x=${a%%.*} y=${b%%.*}
    [ "$x" -gt "$y" ] && return 0
    [ "$x" -lt "$y" ] && return 1
    a=${a#*.} b=${b#*.}
  done
  return 1
}

# The arguments: this script's own, and the rest, in order, the installer's.
version=''
source=''
unpack=''
n=$#
i=0
while [ "$i" -lt "$n" ]; do
  a=$1
  shift
  i=$((i + 1))
  case $a in
    -h | --help) usage "fetches and installs a version of the $PRODUCT" ;;
    --version | --source | --unpack)
      [ "$i" -lt "$n" ] || usage "$a takes a value"
      v=$1
      shift
      i=$((i + 1))
      ;;
    --version=* | --source=* | --unpack=*) v=${a#*=} a=${a%%=*} ;;
    --update-source | --update-source=*) usage "the source is --source, which the installer gets as its --update-source" ;;
    *)
      set -- "$@" "$a"
      continue
      ;;
  esac
  case $a in
    --version) version=$v ;;
    --source) source=${v%/} ;;
    --unpack) unpack=$v ;;
  esac
done
[ -z "$version" ] || is_version "$version" || no "--version takes a version, major.minor.patch: $version"

# Where this product's configuration and versions are. SHAYAN_TEST_ROOT puts /etc under a directory,
# for the tests alone.
root=${SHAYAN_TEST_ROOT:-}
case $PRODUCT in
  host) conf=${XDG_CONFIG_HOME:-$HOME/.config}/shayan/host.env ;;
  relay) conf=$root/etc/shayan-relay/relay.env ;;
  *) no "this script was not packed: it names no product" ;;
esac
setting() { [ -f "$conf" ] && sed -n "s/^$1=//p" "$conf" | sed -n '$p'; }
case $PRODUCT in
  host) installed_in=$HOME/.local/lib/shayan ;;
  *) installed_in=$(setting DIR) || installed_in= ;;
esac
[ -n "$source" ] || source=$(setting UPDATE_SOURCE) || source=
source=${source%/}
[ -n "$source" ] || [ -z "$SITE" ] || source=$SITE/$PRODUCT
[ -n "$source" ] || no "there is no update source: give --source <https address or directory>, or UPDATE_SOURCE in $conf"
# get <from> <to>: <from> is in the source, or beside it in a version's place.
case $source in
  https://*) get() { curl -fsSL --proto '=https' --tlsv1.2 -o "$2" "$1" || no "could not get $1"; } ;;
  /*) get() { cp "$1" "$2" 2>/dev/null || no "$1 is not there"; } ;;
  *) no "the update source is an https address or a directory by its absolute path: $source" ;;
esac
# Where latest is (packages/contract/src/release.ts has the same rule).
case $source in
  https://github.com/*/*/releases/download/*) latest=${source%/releases/download/*}/raw/HEAD/${source##*/}/latest ;;
  *) latest=$source/latest ;;
esac

# The platform of the package: Linux's on x86_64, the one there is.
[ "$(uname -s)" = Linux ] || no "the $PRODUCT runs on Linux, and this is $(uname -s)"
[ "$(uname -m)" = x86_64 ] || no "the $PRODUCT runs on x86_64, and this machine is $(uname -m): it is not supported"
platform=linux-x64
for tool in tar mktemp bash; do
  command -v "$tool" >/dev/null 2>&1 || no "$tool is not here. Nothing was installed."
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' INT TERM HUP

# The version. Without --version, latest, when it is newer than the one installed (or none is).
if [ -n "$version" ]; then
  got=$version
else
  get "$latest" "$tmp/latest"
  got=$(sed -n '1{s/[[:space:]]//g;p;}' "$tmp/latest")
  is_version "$got" || no "$latest does not name a version"
  current=$(readlink "$installed_in/current" 2>/dev/null) || current=
  current=${current##*/}
  if [ -z "$unpack" ] && [ -n "$current" ] && ! newer "$got" "$current"; then
    say "The $PRODUCT $current is installed: it is the latest ($latest names $got). To install another version, give --version."
    exit 0
  fi
fi

# The package.
name=shayan-$PRODUCT-$got-$platform
file=$name.tar.gz
get "$source-v$got/$file" "$tmp/$file"
mkdir "$tmp/unpacked"
tar -xzf "$tmp/$file" -C "$tmp/unpacked" --no-same-owner
[ -f "$tmp/unpacked/$name/install.sh" ] || no "$file has no $name/install.sh: it is not the $PRODUCT $got for $platform. Nothing was installed."
say "The $PRODUCT $got from $source."

if [ -n "$unpack" ]; then
  mkdir -p "$unpack"
  [ ! -e "$unpack/$name" ] || no "$unpack/$name is there already"
  mv "$tmp/unpacked/$name" "$unpack/$name"
  say "Unpacked: $unpack/$name"
  exit 0
fi
set +e
# By bash, not as a program of its own: where /tmp is mounted noexec, as on hardened servers, the
# unpacked install.sh could not be run. Each package's install.sh is a bash script.
bash "$tmp/unpacked/$name/install.sh" "$@" --update-source "$source"
status=$?
exit "$status"
