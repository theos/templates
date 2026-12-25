#!/usr/bin/env bash

./build.sh

TEMPLATES_DIR=$(pwd)

if [[ -d build ]]; then
	rm -r build
fi

mkdir -p build
pushd build &> /dev/null

# Stock Xcode SDKs omit private frameworks (e.g. ControlCenterUIKit) and newer ones drop armv7 stubs, so build against a patched SDK from $THEOS/sdks
export SYSROOT=${SYSROOT:-$THEOS/sdks/iPhoneOS14.5.sdk}
export ISYSROOT=$SYSROOT

failed=0

# For each NIC template
for n in "$TEMPLATES_DIR"/*.nic.tar; do
	nicname=$(basename $n .nic.tar)
	projname=${nicname#*_}
	# Pkg names can't have anything other than alphanum and -+.
	# Class names can't have anything other than alphanum
	# So strip all but alphanum so projects that pull the project name compile
	valid_projname=${projname//[^[:alnum:]]/}
	pkgname="com.example.$(echo "$valid_projname" | tr '[:upper:]' '[:lower:]')"
	# Preference bundles edit the control file of the project they are created in, so give them a parent
	parent=.
	if [[ $nicname == *preference_bundle* ]]; then
		parent=parent
		mkdir -p $parent
		printf 'Package: com.example.parent\nName: Parent\nVersion: 0.0.1\nArchitecture: iphoneos-arm\nDepends: mobilesubstrate\n' > $parent/control
	fi
	# Initialize a project (and accept defaults for special fields)
	if ! (cd $parent && yes | $THEOS/bin/nic.pl -p "$pkgname" -n $valid_projname -u X --nic $n); then
		echo "Failed to instantiate $nicname" >&2
		failed=1
		continue
	fi
	# Build the project in a subshell so a failure can't change our directory
	(cd $parent/$valid_projname && make all) || failed=1
done

popd &> /dev/null

rm -r build

exit $failed
