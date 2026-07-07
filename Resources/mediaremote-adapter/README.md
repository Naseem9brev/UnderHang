# mediaremote-adapter vendoring

Vendor the upstream files from https://github.com/ungive/mediaremote-adapter:

- `bin/mediaremote-adapter.pl`
- `build/MediaRemoteAdapter.framework`
- optionally `build/MediaRemoteAdapterTestClient`

The app expects them under this bundle subdirectory and invokes the helper like:

```sh
/usr/bin/perl <bundle>/mediaremote-adapter/mediaremote-adapter.pl <bundle>/mediaremote-adapter/MediaRemoteAdapter.framework stream
```

Commands used by UnderHang:

- `stream`
- `get`
- `send <id>`
- `seek <seconds>`
- `shuffle <mode>`
- `repeat <mode>`

This file is a placeholder only; the helper itself is not yet vendored.
