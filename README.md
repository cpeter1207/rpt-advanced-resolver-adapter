# RPT Advanced system DNS resolver adapter

Native, versioned system DNS adapter for RPT Advanced Standalone control
threads. It uses libc's address lookup and libresolv's SRV query/parser. It
does not own DNS configuration, network protocol policy, retries or caching.

The production implementation and public header were copied byte-for-byte
from RPT Advanced controller alpha36, commit
`99c1867b09d128dabc4f537d0800fa6df7381622`.
The public header, SONAME, symbol, and descriptor layout are unchanged.
`RELEASE-SOURCE.sha256` and `RELEASE-SOURCE.git-objects` record the original files.

The independent runtime installs in the standard multiarch library directory.
Its package names and SDK header path are distinct so they can coexist with
the legacy controller exact-version dependencies and their private files. A
later consuming controller must explicitly load the new path and depend on
the independent package; this candidate does not change or install it.

In the quality build environment, run `make quality` and `make platform-verify`.
The ABI smoke loads the staged package library, uses numeric addresses,
and injects one SRV answer at the system query boundary without DNS I/O.

A version tag on a verified merged revision uses the shared native release
workflow. It builds the same source archive and split Debian artifacts as the
platform check without re-running the full test suite. Independent signed
archive intake and any controller migration are separate changes; this
workflow requests neither archive refresh nor image build.
