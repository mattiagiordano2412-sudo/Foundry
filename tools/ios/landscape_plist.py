"""Set and verify the two supported landscape device orientations."""
import argparse
import plistlib
from pathlib import Path

KEYS = ("UISupportedInterfaceOrientations", "UISupportedInterfaceOrientations~ipad")
LANDSCAPE = ("UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight")


def configure(metadata):
    for key in KEYS:
        metadata[key] = list(LANDSCAPE)
    check(metadata)


def check(metadata):
    for key in KEYS:
        assert set(metadata.get(key, ())) == set(LANDSCAPE), (key, metadata.get(key))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("plist", type=Path)
    cli.add_argument("--configure", action="store_true")
    args = cli.parse_args()
    original = args.plist.read_bytes()
    metadata = plistlib.loads(original)
    if args.configure:
        configure(metadata)
        file_format = plistlib.FMT_BINARY if original.startswith(b"bplist") else plistlib.FMT_XML
        args.plist.write_bytes(plistlib.dumps(metadata, fmt=file_format, sort_keys=False))
    check(metadata)
    print("Both landscape orientations enabled on iPhone and iPad")
