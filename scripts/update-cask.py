#!/usr/bin/env python3
"""Pin the cask to a verified public release installer or ZIP."""

import argparse
import hashlib
import os
from pathlib import Path
import re
import tempfile
from urllib.error import HTTPError
from urllib.request import urlopen

from release import configuration


def render_cask(template: str, version: str, checksum: str) -> str:
    configuration(version, "production")
    if not re.fullmatch(r"[0-9a-fA-F]{64}", checksum) or checksum == "0" * 64:
        raise ValueError("Use the release asset's actual 64-character SHA-256.")
    if template.count("@VERSION@") != 1 or template.count("@SHA256@") != 1:
        raise ValueError("The cask template must contain exactly one version and checksum placeholder.")
    return template.replace("@VERSION@", version).replace("@SHA256@", checksum.lower())


def version_order(version):
    base, _, prerelease = version.partition("-")
    identifiers = tuple((0, int(part)) if part.isdigit() else (1, part)
                        for part in (prerelease.split(".") if prerelease else ()))
    return tuple(map(int, base.split("."))), not prerelease, identifiers


def verified_checksum(release, asset, *, optional=False):
    url = f"https://github.com/anonimizerme/eye-saver/releases/download/{release['tag']}/{asset}"
    try:
        with urlopen(f"{url}.sha256", timeout=30) as response:
            checksum = response.read(256).decode("ascii")
    except HTTPError as error:
        if optional and error.code == 404:
            return None
        raise
    expected = re.fullmatch(r"([0-9a-fA-F]{64})  " + re.escape(asset) + r"\n?", checksum)
    if not expected:
        raise ValueError(f"The published checksum must name {asset}.")

    digest = hashlib.sha256()
    with urlopen(url, timeout=30) as response:
        while chunk := response.read(1024 * 1024):
            digest.update(chunk)
    if digest.hexdigest() != expected[1].lower():
        raise ValueError(f"SHA-256 mismatch for the published {asset}.")
    return digest.hexdigest()


def update_cask(root, version, checksum, *, installer=False):
    output = root / "Casks/eye-saver.rb"
    current = output.read_text() if output.exists() else ""
    release = configuration(version, "production")
    if checksum is None:
        pinned = re.search(r'^  version "([^"]+)"$', current, re.MULTILINE)
        if not pinned:
            raise ValueError("Could not read the current cask version.")
        if version_order(version) < version_order(pinned[1]):
            print(f"v{version} is older than the cask's v{pinned[1]}; skipping update.")
            return
        checksum = verified_checksum(release, release["installer_asset"], optional=not installer)
        installer = checksum is not None
        if not installer:
            checksum = verified_checksum(release, release["asset"])
        print(f"Verified public {'installer' if installer else 'ZIP'} for v{version} against its published SHA-256.")

    template = "eye-saver.pkg.rb.in" if installer else "eye-saver.rb.in"
    content = render_cask((root / "Casks" / template).read_text(), version, checksum)
    if content == current:
        print(f"The cask already pins v{version} with this checksum.")
        return
    with tempfile.NamedTemporaryFile(mode="w", dir=output.parent, encoding="utf-8", delete=False) as stream:
        temporary = Path(stream.name)
        stream.write(content)
    try:
        temporary.chmod(0o644)
        os.replace(temporary, output)
    finally:
        temporary.unlink(missing_ok=True)
    print(f"Pinned eye-saver cask to v{version}.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", help="Release version without the v prefix")
    parser.add_argument("sha256", nargs="?", help="SHA-256 of the asset (verify against GitHub if omitted)")
    parser.add_argument("--pkg", action="store_true", help="Require the signed .pkg format")
    args = parser.parse_args()
    try:
        update_cask(Path(__file__).resolve().parent.parent, args.version, args.sha256, installer=args.pkg)
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
