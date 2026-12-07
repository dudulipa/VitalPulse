#!/usr/bin/env python3
"""Cria simuladores dedicados (iPhone + Apple Watch) com UDIDs explícitos.

Nunca usa o alias `booted`: grava IPHONE_UDID / WATCH_UDID (e PAIR_ID com --pair) no $GITHUB_ENV.
Uso: python3 .github/scripts/create_simulators.py [--pair]
"""
import json
import os
import subprocess
import sys

PREFERRED_IPHONES = ["iPhone 17 Pro", "iPhone 17", "iPhone 16 Pro"]
PREFERRED_WATCHES = [
    "Apple Watch Series 11 (46mm)",
    "Apple Watch Series 10 (46mm)",
    "Apple Watch Series 11 (42mm)",
]


def simctl_json(*args):
    out = subprocess.check_output(["xcrun", "simctl", "list", *args, "-j"], text=True)
    return json.loads(out)


def version_key(runtime):
    return [int(part) for part in runtime["version"].split(".") if part.isdigit()]


def latest_runtime(runtimes, platform):
    candidates = [r for r in runtimes if r.get("platform") == platform and r.get("isAvailable")]
    if not candidates:
        sys.exit(f"ERROR: nenhum runtime {platform} disponível")
    return sorted(candidates, key=version_key, reverse=True)[0]


def pick_device_type(runtime, preferred, prefix):
    types = runtime.get("supportedDeviceTypes", [])
    by_name = {t["name"]: t for t in types}
    for name in preferred:
        if name in by_name:
            return by_name[name]
    fallback = [t for t in types if t["name"].startswith(prefix)]
    if not fallback:
        sys.exit(f"ERROR: nenhum device type '{prefix}' em {runtime['name']}")
    return fallback[-1]


def create(name, device_type, runtime):
    return subprocess.check_output(
        ["xcrun", "simctl", "create", name, device_type["identifier"], runtime["identifier"]],
        text=True,
    ).strip()


def main():
    pair = "--pair" in sys.argv[1:]
    runtimes = simctl_json("runtimes")["runtimes"]
    ios = latest_runtime(runtimes, "iOS")
    watchos = latest_runtime(runtimes, "watchOS")

    iphone_type = pick_device_type(ios, PREFERRED_IPHONES, "iPhone")
    watch_type = pick_device_type(watchos, PREFERRED_WATCHES, "Apple Watch")

    iphone_udid = create("VitalPulse CI iPhone", iphone_type, ios)
    watch_udid = create("VitalPulse CI Watch", watch_type, watchos)
    print(f"iPhone: {iphone_type['name']} | {ios['name']} | UDID {iphone_udid}")
    print(f"Watch : {watch_type['name']} | {watchos['name']} | UDID {watch_udid}")

    env_lines = [
        f"IPHONE_UDID={iphone_udid}",
        f"IPHONE_NAME={iphone_type['name']}",
        f"WATCH_UDID={watch_udid}",
        f"WATCH_NAME={watch_type['name']}",
    ]

    if pair:
        pair_id = subprocess.check_output(
            ["xcrun", "simctl", "pair", watch_udid, iphone_udid], text=True
        ).strip()
        print(f"Pair  : {pair_id}")
        env_lines.append(f"PAIR_ID={pair_id}")

    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as env_file:
        env_file.write("\n".join(env_lines) + "\n")


if __name__ == "__main__":
    main()
