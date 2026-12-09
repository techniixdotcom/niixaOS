The build takes `niixarch-logo.png` and `niix-background.png` from this folder.

A file that is missing here is copied from this PC when it runs niixaOS
(`/usr/share/pixmaps`, `/usr/share/backgrounds/niix`), otherwise downloaded,
and a downloaded copy is kept in `cache/assets` for later builds.

`niixarch-logo.svg` is the source of the logo: after changing it, run
`rsvg-convert -w 256 -h 256 niixarch-logo.svg -o niixarch-logo.png`.
