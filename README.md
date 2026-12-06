# s2n-tls Debian packages

Debian 13 (Trixie) **amd64** packages for [aws/s2n-tls](https://github.com/aws/s2n-tls).
This repository contains packaging only. GitHub Actions checks out the pinned
upstream commit from `upstream.env` before building; upstream source is never vendored.

The workflow builds `libs2n1`, `libs2n-dev`, `s2n-tls-tools`, and debug symbol packages
using Trixie's OpenSSL and Debian hardening flags. Unit tests run separately so
the shipped library does not expose the private symbols needed by upstream tests.
Lintian errors fail the build, without lintian overrides. Warnings remain visible
in the log. The first release produces `initial-upload-closes-no-bugs` warnings
because this GitHub distribution does not close a Debian archive ITP bug.

## Build and release

Push to `master`/`main`, open a pull request, or run the workflow manually to build
and download the `s2n-tls-trixie-amd64` Actions artifact. All compilation and
package validation happen on GitHub in a `debian:trixie` container.

To publish a release, push a tag matching the Debian changelog version:

```sh
git tag v1.7.15-3
git push origin v1.7.15-3
```

After tests, packaging and lintian pass, the workflow creates a GitHub Release
and attaches the `.deb` files, build metadata, lintian log and SHA256 checksums.
The repository must allow GitHub Actions to create releases with `GITHUB_TOKEN`.

Install the runtime and development packages together on Trixie:

```sh
sudo apt install ./libs2n1_*_amd64.deb ./libs2n-dev_*_amd64.deb
```

Install the client and server testing utilities separately:

```sh
sudo apt install ./s2n-tls-tools_*_amd64.deb
s2nc --help
s2nd --help
```

The tools statically link s2n-tls and dynamically link system OpenSSL. They are
built separately because upstream's CLI targets require its test configuration.
Update this tools package when updating s2n-tls. These are testing utilities;
this OpenSSL build does not provide s2n-tls post-quantum support.

## Update upstream

Update the release version and full commit SHA in `upstream.env`, and add a
matching entry to `debian/changelog`. Review upstream licensing, installed files
and ABI changes when updating. If the library SONAME changes, update the runtime
package name and development dependency. Increment the Debian revision for
packaging-only changes.

Packaging is licensed under Apache-2.0; see `debian/copyright`.
