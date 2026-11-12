#!/usr/bin/env python3
# This file is distributed under the MIT License <https://mit-license.org>
"""
Generates `Secrets.swift` from `Secrets.swift.template.source` by injecting
local secret values from `Secrets.env`.

Triggered by the Run Script Build Phase, Generate Secrets.

1. Reads the committed Swift template (`Secrets.swift.template.source` by
  default) containing placeholder tokens such as `__CAMERA_PASSWORD__`.
2. Checks for the local, gitignored `Secrets.env` file:
  - If missing (e.g., on a fresh clone or CI environment), emits an Xcode
    warning and writes `Secrets.swift` with the raw placeholders intact so
    the project still compiles.
  - If present, parses `KEY=VALUE` entries and replaces
    each placeholder key in the template with its corresponding value.
3. Writes the resulting Swift file to `<output_swift_file>`.
"""
import os
import sys


def main() -> int:
    if len(sys.argv) < 3:
        print("error: Usage: inject_secrets.py <secrets_file> <output_swift_file> [template_swift_file]", file=sys.stderr)
        return 1

    secrets_path = sys.argv[1]
    output_path = sys.argv[2]
    template_path = sys.argv[3] if len(sys.argv) >= 4 else f"{output_path}.template.source"

    if not os.path.isfile(template_path):
        print(f"error: Template Swift file not found at '{template_path}'.", file=sys.stderr)
        return 1

    with open(template_path, "r", encoding="utf-8") as f:
        content = f.read()

    if not os.path.isfile(secrets_path):
        print(f"warning: Secrets file not found at '{secrets_path}'. Generating '{output_path}' with placeholders.")
        with open(output_path, "w", encoding="utf-8") as f:
            f.write(content)
        return 0

    with open(secrets_path, "r", encoding="utf-8") as f:
        for raw_line in f:
            line = raw_line.rstrip("\r\n")
            stripped = line.strip()
            if not stripped or stripped.startswith("#") or "=" not in line:
                continue

            key, value = line.split("=", 1)
            key = key.strip()
            if not key:
                continue

            if len(value) >= 2 and value[0] == value[-1] and value[0] in ('"', "'"):
                value = value[1:-1]

            escaped_value = value.replace("\\", "\\\\").replace('"', '\\"')
            content = content.replace(key, escaped_value)

    with open(output_path, "w", encoding="utf-8") as f:
        f.write(content)

    return 0


if __name__ == "__main__":
    sys.exit(main())
