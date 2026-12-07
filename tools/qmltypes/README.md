# Quickshell qmltypes

Generated from Quickshell v0.3.1 (source tag `v0.3.1`, Qt 6.10.2) so `qmllint`
can resolve `Quickshell.*` types and their properties.

The installed `qs` is a static binary and does not ship qmltypes. To regenerate
against a future Quickshell/Qt version:

```sh
git clone --depth 1 --branch v0.3.1 https://github.com/quickshell-mirror/quickshell /tmp/quickshell-src
cmake -S /tmp/quickshell-src -B /tmp/quickshell-build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DCRASH_HANDLER=OFF -DUSE_JEMALLOC=OFF \
  -DX11=OFF -DI3=OFF -DSERVICE_PAM=OFF -DSERVICE_POLKIT=OFF -DSERVICE_GREETD=OFF \
  -DSERVICE_NOTIFICATIONS=OFF -DSERVICE_STATUS_NOTIFIER=OFF -DSCREENCOPY=OFF
TARGETS=$(ninja -C /tmp/quickshell-build -t targets all | grep '\.qmltypes:' | cut -d: -f1 | sort -u)
ninja -C /tmp/quickshell-build $TARGETS
rm -rf tools/qmltypes/Quickshell
cp -a /tmp/quickshell-build/qml_modules/Quickshell tools/qmltypes/
```

`make lint` uses `QMLTYPES=tools/qmltypes` by default. The committed metadata
is intentionally limited to the modules this shell imports.
