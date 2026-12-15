# s2n-tls Debian packages

Debian 13 (Trixie) **amd64** packages for [aws/s2n-tls](https://github.com/aws/s2n-tls).
This repository contains packaging only. GitHub Actions checks out the pinned
upstream commits from `upstream.env` before building; neither s2n-tls nor AWS-LC
source is vendored in this repository.

The workflow builds `libs2n1`, `libs2n-dev`, `s2n-tls-tools`, and debug symbol packages
with embedded **AWS-LC 5.17.0** and Debian hardening flags. Unit tests run separately so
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
git tag v1.7.15-4
git push origin v1.7.15-4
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

The runtime library embeds AWS-LC with hidden crypto symbols. The tools statically
link s2n-tls and AWS-LC, using upstream's symbol prefixing to isolate AWS-LC.
No system OpenSSL libraries or headers are replaced or required by these packages.
The tools are built separately because upstream's CLI targets require its test
configuration. These are testing utilities.

Post-quantum policies include `default_pq` and `cnsa_2`. The latter requires
ML-KEM-1024, ML-DSA-87 certificates and TLS_AES_256_GCM_SHA384:

```sh
s2nc --ciphers cnsa_2 example.com 443
```

CI runs AWS-LC crypto tests, s2n-tls unit tests, an installed CMake consumer, and
a localhost CNSA-policy handshake between the installed tools with certificate
verification enabled. It also checks for external OpenSSL linkage and leaked
crypto symbols. The release includes the handshake and linkage logs.

This embeds the standard AWS-LC release, **not a FIPS-validated build**. Algorithm
support does not establish full CNSA compliance or NSA/NIAP approval.

## Update upstream

Update the release version and full commit SHA in `upstream.env`, and add a
matching entry to `debian/changelog`. Review upstream licensing, installed files
and ABI changes when updating. If the library SONAME changes, update the runtime
package name and development dependency. Increment the Debian revision for
packaging-only changes.

Update the AWS-LC version and SHA together in `upstream.env`. Because AWS-LC is
embedded, AWS-LC security fixes require rebuilding and upgrading the s2n-tls
packages; updating system OpenSSL does not update the embedded copies. Complete
AWS-LC licensing and notices are included in each binary package.

Packaging is licensed under Apache-2.0; see `debian/copyright`.
