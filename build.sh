#! /bin/bash

RPC_VERSION_FOLDER="rpclib-2.3.0"
folder_name="Release"
build_dir=build

# Apply the local rpclib shutdown-deadlock patch to the (gitignored) downloaded
# rpclib source before building. Idempotent: skips if already applied. Fixes the
# UE editor hang on PIE Stop where rpc::server's destructor join_all() never
# completes because io_service::stop() doesn't wake an idle reactor worker.
# See patches/rpclib-2.3.0-shutdown-deadlock.patch.
RPC_SERVER_CC="external/${RPC_VERSION_FOLDER:+rpclib/$RPC_VERSION_FOLDER}/lib/rpc/server.cc"
if [ -f "$RPC_SERVER_CC" ] && ! grep -q "acceptor_.close(ec)" "$RPC_SERVER_CC"; then
    echo "Applying rpclib shutdown-deadlock patch..."
    patch -p1 < patches/rpclib-2.3.0-shutdown-deadlock.patch
fi


mkdir -p build
cd build

cmake ../cmake -DCMAKE_POLICY_VERSION_MINIMUM=3.5

make -j$(sysctl -n hw.ncpu)

cd ..

mkdir -p AirLib/lib/x64/$folder_name
mkdir -p AirLib/deps/rpclib/lib
mkdir -p AirLib/deps/MavLinkCom/lib
cp $build_dir/output/lib/libAirLib.a AirLib/lib
cp $build_dir/output/lib/libMavLinkCom.a AirLib/deps/MavLinkCom/lib
cp $build_dir/output/lib/librpc.a AirLib/deps/rpclib/lib/librpc.a

# Update AirLib/lib, AirLib/deps, Plugins folders with new binaries
rsync -a --delete build/output/lib/ AirLib/lib/x64/$folder_name
rsync -a --delete external/rpclib/$RPC_VERSION_FOLDER/include AirLib/deps/rpclib
rsync -a --delete MavLinkCom/include AirLib/deps/MavLinkCom
rsync -a --delete AirLib Unreal/Plugins/AirSim/Source
rm -rf Unreal/Plugins/AirSim/Source/AirLib/src

# Update all environment projects 
for d in ~/Documents/Unreal\ Projects/*; do
    # Skip if not a directory
    [ -d "$d" ] || continue
    # Skip if symbolic link
    [ -L "${d%/}" ] && continue

    # Execute clean.sh if it exists and is executable
    if [ -x "$d/clean.sh" ]; then
        "$d/clean.sh"
    fi

    # Ensure Plugins directory exists
    mkdir -p "$d/Plugins"

    # Sync AirSim plugin into Plugins directory
    rsync -a --delete Unreal/Plugins/AirSim/ "$d/Plugins/AirSim/"
done

echo ""
echo ""
echo "=================================================================="
echo " Colosseum plugin is built! Here's how to build Unreal project."
echo "=================================================================="
echo "All environments under Unreal/Environments have been updated."
echo ""
echo "For further info see the docs:"
echo "https://codexlabsllc.github.io/Colosseum/build_linux/"
echo "=================================================================="