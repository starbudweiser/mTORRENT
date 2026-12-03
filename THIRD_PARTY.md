# Third-party components

mTORRENT is a Swift port of [tork](https://github.com/melqtx/tork) by melqtx (MIT).

The app bundle ships these programs and libraries, built by Homebrew and unmodified apart from their library paths and code signature:

| Component | Version | License | Source code |
| --- | --- | --- | --- |
| Transmission (transmission-daemon, separate process) | 4.1.4 | GPL-2.0 or GPL-3.0 | https://github.com/transmission/transmission/releases |
| libevent | 2.1.13_1 | BSD-3-Clause | https://github.com/libevent/libevent |
| MiniUPnPc | 2.3.5 | BSD-3-Clause | https://github.com/miniupnp/miniupnp |
| libpsl | 0.23.3 | MIT | https://github.com/rockdaboot/libpsl |
| kepubify | 5.0.0 | MIT | https://github.com/pgaskin/kepubify |

Their license texts are in `mTORRENT.app/Contents/Resources/Licenses`. mTORRENT is not affiliated with their authors.

It also ships the Atkinson Hyperlegible Next font (SIL Open Font License 1.1, https://github.com/googlefonts/atkinson-hyperlegible-next), used by the optional highly legible font setting. License text: `Contents/Resources/fonts/OFL.txt`.
