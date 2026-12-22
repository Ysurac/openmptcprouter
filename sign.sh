#!/bin/sh
# Sign the sysupgrade images of a finished build with the usign key, outside
# the buildroot so that no package build can read the private key. Same steps
# as Build/append-metadata with CONFIG_SIGN_FIRMWARE: /lib/upgrade/fwtool.sh
# checks the result against the key-build.pub that build.sh put in the image.
# Usage: sign.sh [key] [target/kernel], with key.pub next to key
set -e

key=${1:-key-build}
path=${2:-x86_64/6.18}
targets=$path/source/bin/targets

[ -s "$key" ] && [ -s "$key.pub" ] || { echo "sign.sh: $key or $key.pub missing" >&2; exit 1; }
[ -d "$targets" ] || exit 0
# ucert runs usign from PATH
PATH=$(cd "$path/source/staging_dir/host/bin" && pwd):$PATH

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/keys"
cp "$key.pub" "$tmp/keys/$(sed -n 2p "$key.pub" | base64 -d | od -An -tx1 -j2 -N8 | tr -d ' \n')"
# ucert -I is deterministic: no .ucert file to keep with the key
ucert -I -c "$tmp/key.ucert" -p "$key.pub" -s "$key"

find "$targets" -path '*/packages' -prune -o -type f -print | while IFS= read -r img; do
	# Only sysupgrade images carry metadata; a signed one is left as it is
	fwtool -q -i /dev/null "$img" 2>/dev/null || continue
	! fwtool -q -s /dev/null "$img" 2>/dev/null || continue
	cp "$tmp/key.ucert" "$tmp/img.ucert"
	usign -S -m "$img" -s "$key" -x "$tmp/img.sig"
	# ucert -A returns 1 on success (write_file's true): the check below catches a failure
	ucert -A -c "$tmp/img.ucert" -x "$tmp/img.sig" || :
	fwtool -S "$tmp/img.ucert" "$img"
	# Check it the way the router does
	fwtool -q -s "$tmp/check.ucert" "$img"
	fwtool -q -T -s /dev/null "$img" | ucert -V -m - -c "$tmp/check.ucert" -P "$tmp/keys" >/dev/null
	echo "Signed $img"
	echo "$img" >> "$tmp/signed"
done

[ -s "$tmp/signed" ] || exit 0
# The signature changes the image hash that make checksum and
# json_overview_image_info recorded (sha256_unsigned stays right)
while IFS= read -r img; do
	dir=${img%/*}
	name=${img##*/}
	hash=$(sha256sum "$img" | cut -d' ' -f1)
	if [ -f "$dir/sha256sums" ]; then
		awk -v f="$name" -v h="$hash" '{ if (substr($0, index($0, " *") + 2) == f) print h " *" f; else print }' "$dir/sha256sums" > "$tmp/sums"
		cat "$tmp/sums" > "$dir/sha256sums"
	fi
	if [ -f "$dir/profiles.json" ]; then
		python3 - "$dir/profiles.json" "$name" "$hash" <<-'EOF'
		import json, sys
		path, name, sha = sys.argv[1:]
		with open(path) as f:
		    data = json.load(f)
		for profile in data.get("profiles", {}).values():
		    for image in profile.get("images", []):
		        if image.get("name") == name:
		            image["sha256"] = sha
		with open(path, "w") as f:
		    json.dump(data, f, sort_keys=True, separators=(",", ":"))
		EOF
	fi
done < "$tmp/signed"
