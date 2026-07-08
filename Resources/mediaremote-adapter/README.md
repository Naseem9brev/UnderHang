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
and copies the generated framework and optional test client into `vendor/` at
the repo root.

Those generated artifacts are gitignored. The app embeds the framework from
`Contents/Frameworks` at build time.

The `.pl`, license, and this README stay tracked under
`Resources/mediaremote-adapter/`.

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
