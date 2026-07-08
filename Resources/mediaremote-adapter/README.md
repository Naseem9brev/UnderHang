# mediaremote-adapter vendoring

UnderHang vendors the upstream Perl entrypoint from
https://github.com/ungive/mediaremote-adapter at:

- `Resources/mediaremote-adapter/mediaremote-adapter.pl`
- `Resources/mediaremote-adapter/LICENSE`

To build and vendor the macOS framework locally, run:

```sh
brew install cmake
./scripts/install-adapter.sh
```

The script clones the pinned upstream commit, builds the framework with CMake,
and copies these generated artifacts into this folder:

- `MediaRemoteAdapter.framework/`
- `MediaRemoteAdapterTestClient` when the upstream build produces it

Those generated artifacts are gitignored. The `.pl`, license, and this README
are the tracked files under version control.

UnderHang invokes the helper through:

```sh
/usr/bin/perl <bundle>/mediaremote-adapter/mediaremote-adapter.pl <bundle>/mediaremote-adapter/MediaRemoteAdapter.framework stream
```

Commands used by UnderHang:

- `stream`
- `get`
- `send <id>`
- `seek <microseconds>`
- `shuffle <mode>`
- `repeat <mode>`
