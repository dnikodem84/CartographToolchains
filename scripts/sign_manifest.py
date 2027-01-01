#!/usr/bin/env python3
import argparse
import base64
import hashlib
import json
import os
import pathlib
import subprocess
import sys
import tempfile

REPOSITORY_ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST_PATH = REPOSITORY_ROOT / "toolchains.json"
ENVELOPE_PATH = REPOSITORY_ROOT / "toolchains.signed.json"
PUBLIC_KEY_PATH = REPOSITORY_ROOT / "keys" / "manifest-signing.pub.pem"
KEY_VARIABLE = "MANIFEST_SIGNING_KEY"
ENVELOPE_FORMAT = 1


def run(arguments, input_bytes=None):
    return subprocess.run(arguments, input=input_bytes, capture_output=True, check=True).stdout


def key_identifier(public_key_pem):
    der = run(["openssl", "pkey", "-pubin", "-outform", "DER"], public_key_pem)
    return hashlib.sha256(der).hexdigest()[:16]


def signature_valid(public_key_path, message_path, signature_path):
    result = subprocess.run(
        ["openssl", "pkeyutl", "-verify", "-pubin", "-inkey", str(public_key_path), "-rawin",
         "-in", str(message_path), "-sigfile", str(signature_path)],
        capture_output=True)
    return result.returncode == 0


def verify_envelope():
    if not PUBLIC_KEY_PATH.exists() and not ENVELOPE_PATH.exists():
        print("No public key and no signed manifest. Nothing to verify.")
        return 0
    if not PUBLIC_KEY_PATH.exists() or not ENVELOPE_PATH.exists():
        print(f"Need both {PUBLIC_KEY_PATH.name} and {ENVELOPE_PATH.name}.", file=sys.stderr)
        return 1
    envelope = json.loads(ENVELOPE_PATH.read_text())
    if envelope["format"] != ENVELOPE_FORMAT:
        print(f"Signed manifest format {envelope['format']} not supported.", file=sys.stderr)
        return 1
    identifier = key_identifier(PUBLIC_KEY_PATH.read_bytes())
    if envelope["key"] != identifier:
        print(f"Signed manifest names key {envelope['key']}. Public key is {identifier}.", file=sys.stderr)
        return 1
    with tempfile.TemporaryDirectory() as folder:
        message_path = pathlib.Path(folder) / "manifest"
        signature_path = pathlib.Path(folder) / "signature"
        message_path.write_bytes(envelope["manifest"].encode("utf-8"))
        signature_path.write_bytes(base64.b64decode(envelope["signature"], validate=True))
        if not signature_valid(PUBLIC_KEY_PATH, message_path, signature_path):
            print("Signature not valid.", file=sys.stderr)
            return 1
    serial = json.loads(envelope["manifest"])["serial"]
    print(f"Signature valid. Key {identifier}, serial {serial}.")
    if envelope["manifest"] != MANIFEST_PATH.read_text():
        print(f"{ENVELOPE_PATH.name} holds another manifest than {MANIFEST_PATH.name}.")
    return 0


def sign_manifest():
    private_key = os.environ.get(KEY_VARIABLE, "")
    if not private_key.strip():
        if PUBLIC_KEY_PATH.exists():
            print(f"{KEY_VARIABLE} not set. {PUBLIC_KEY_PATH.name} exists, so signing is required.", file=sys.stderr)
            return 1
        print(f"{KEY_VARIABLE} not set and no public key. Signing skipped.")
        return 0
    manifest_text = MANIFEST_PATH.read_text()
    with tempfile.TemporaryDirectory() as folder:
        key_path = pathlib.Path(folder) / "key.pem"
        key_path.touch(mode=0o600)
        key_path.write_text(private_key if private_key.endswith("\n") else private_key + "\n")
        signature_path = pathlib.Path(folder) / "signature"
        public_key_pem = run(["openssl", "pkey", "-in", str(key_path), "-pubout"])
        run(["openssl", "pkeyutl", "-sign", "-inkey", str(key_path), "-rawin",
             "-in", str(MANIFEST_PATH), "-out", str(signature_path)])
        signature = signature_path.read_bytes()
    if len(signature) != 64:
        print("Key is not Ed25519.", file=sys.stderr)
        return 1
    identifier = key_identifier(public_key_pem)
    if PUBLIC_KEY_PATH.exists() and key_identifier(PUBLIC_KEY_PATH.read_bytes()) != identifier:
        print(f"{KEY_VARIABLE} does not match {PUBLIC_KEY_PATH.name}.", file=sys.stderr)
        return 1
    envelope = {
        "format": ENVELOPE_FORMAT,
        "key": identifier,
        "manifest": manifest_text,
        "signature": base64.b64encode(signature).decode("ascii"),
    }
    ENVELOPE_PATH.write_text(json.dumps(envelope, indent=2) + "\n")
    print(f"Wrote {ENVELOPE_PATH.name}: key {identifier}, serial {json.loads(manifest_text)['serial']}")
    return 0


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify", action="store_true")
    arguments = parser.parse_args()
    return verify_envelope() if arguments.verify else sign_manifest()


if __name__ == "__main__":
    sys.exit(main())
