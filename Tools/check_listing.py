#!/usr/bin/env python3
"""Reads a version's App Store listing back out of App Store Connect and checks it.

Read-only: every call here is a GET. It prints, for each language, what the store
has for the version page (promotional text, description, keywords, What's New, the
URLs, and how many screenshots and previews each device has), the app-level name and
subtitle, and the purchase's name and description, then checks every field against
the store's limits and against the languages the game ships in. A field that is
missing or over its limit is a problem; the run fails if there are any, so a red
run means something to fix before pressing Submit for Review.

    APP_STORE_CONNECT_API_KEY_ID=... APP_STORE_CONNECT_ISSUER_ID=... \\
    APP_STORE_CONNECT_API_KEY_CONTENT="$(cat AuthKey.p8)" \\
    Tools/check_listing.py --version 1.6.0

It signs in with the same key the release uploads with, through the client in
bootstrap_signing.py.
"""

from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bootstrap_signing import AppStoreConnect, Failure  # noqa: E402

BUNDLE_ID = "com.pigpen.app"
PRODUCT_ID = "com.pigpen.app.fullgame"

# Every language the game is translated into, as App Store Connect names them. Russian
# may be stored as "ru" or "ru-RU" depending on how it was added, so both are accepted.
LANGUAGES = {"en-US": ("en-US",), "de-DE": ("de-DE",), "ru": ("ru", "ru-RU")}

VERSION_LIMITS = {
    "promotionalText": 170,
    "description": 4000,
    "keywords": 100,
    "whatsNew": 4000,
}
# Fields the store requires on an update's version page. Promotional text is optional.
VERSION_REQUIRED = ("description", "keywords", "whatsNew", "supportUrl")
INFO_LIMITS = {"name": 30, "subtitle": 30}
PURCHASE_LIMITS = {"name": 30, "description": 45}

# Labels for the display types App Store Connect reports; any other type prints as named.
DEVICES = {
    "APP_IPHONE_69": "iPhone 6.9″",
    "APP_IPHONE_67": "iPhone 6.7″",
    "APP_IPAD_PRO_3GEN_129": "iPad 13″",
}


def all_pages(api: AppStoreConnect, path: str, params: dict[str, str] | None = None) -> list[dict]:
    params = dict(params or {})
    params.setdefault("limit", "200")
    response = api.request("GET", path, params=params)
    data = list(response.get("data", []))
    following = response.get("links", {}).get("next")
    while following:
        relative = following.replace("https://api.appstoreconnect.apple.com", "")
        response = api.request("GET", relative)
        data += response.get("data", [])
        following = response.get("links", {}).get("next")
    return data


def language_of(locale: str) -> str | None:
    for language, spellings in LANGUAGES.items():
        if locale in spellings:
            return language
    return None


class Report:
    def __init__(self) -> None:
        self.problems: list[str] = []

    def problem(self, text: str) -> None:
        self.problems.append(text)
        print(f"  ✗ {text}")

    def field(self, where: str, name: str, value: str | None, limit: int | None, required: bool) -> None:
        if not value:
            if required:
                self.problem(f"{where}: {name} is empty")
            else:
                print(f"  · {name}: (empty)")
            return
        length = len(value)
        size = f"{length}/{limit}" if limit else f"{length}"
        if limit and length > limit:
            self.problem(f"{where}: {name} is {length} characters, over the {limit} limit")
        shown = value if length <= 300 else value[:300] + " …"
        indented = shown.replace("\n", "\n      ")
        print(f"  ✓ {name} ({size}):\n      {indented}")


def check_version(api: AppStoreConnect, app_id: str, version_string: str, report: Report) -> None:
    # Every version, matched here rather than by the API's filter, so a version entered as
    # "1.6" still matches 1.6.0 and a miss can say what is there instead.
    versions = all_pages(api, f"/v1/apps/{app_id}/appStoreVersions")

    def same(a: str, b: str) -> bool:
        def parts(text: str) -> list[int]:
            numbers = [int(p) if p.isdigit() else -1 for p in text.split(".")]
            while numbers and numbers[-1] == 0:
                numbers.pop()
            return numbers
        return parts(a) == parts(b)

    matches = [
        v for v in versions
        if same(v["attributes"].get("versionString", ""), version_string)
        and v["attributes"].get("platform", "IOS") == "IOS"
    ]
    if not matches:
        found = ", ".join(
            f"{v['attributes'].get('versionString')} ({v['attributes'].get('appStoreState') or v['attributes'].get('appVersionState')})"
            for v in versions[:8]
        ) or "none"
        report.problem(f"no iOS version {version_string} in App Store Connect; it has: {found}")
        return
    version = matches[0]
    state = version["attributes"].get("appStoreState") or version["attributes"].get("appVersionState")
    print(f"\n== Version {version_string} ({state}) ==")

    build = api.request("GET", f"/v1/appStoreVersions/{version['id']}/build").get("data")
    if build:
        print(f"  ✓ build attached: {build['attributes'].get('version')}")
    else:
        print("  · no build attached yet (pick one once the upload has processed)")

    localizations = all_pages(api, f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations")
    seen = set()
    for localization in sorted(localizations, key=lambda item: item["attributes"]["locale"]):
        attributes = localization["attributes"]
        locale = attributes["locale"]
        language = language_of(locale)
        seen.add(language)
        print(f"\n-- {locale} version page --")
        if language is None:
            print("  · not one of the game's languages; listed for information")
        for name in ("promotionalText", "description", "keywords", "whatsNew"):
            report.field(locale, name, attributes.get(name), VERSION_LIMITS[name], name in VERSION_REQUIRED)
        report.field(locale, "supportUrl", attributes.get("supportUrl"), None, True)
        report.field(locale, "marketingUrl", attributes.get("marketingUrl"), None, False)

        sets = all_pages(
            api,
            f"/v1/appStoreVersionLocalizations/{localization['id']}/appScreenshotSets",
            {"include": "appScreenshots"},
        )
        counts = {
            item["attributes"]["screenshotDisplayType"]: len(
                item.get("relationships", {}).get("appScreenshots", {}).get("data", [])
            )
            for item in sets
        }
        if not any(counts.values()):
            print("  · no screenshots of its own (the store shows English's)")
        for display, count in sorted(counts.items()):
            print(f"  ✓ {DEVICES.get(display, display)} screenshots: {count}")

        previews = all_pages(
            api,
            f"/v1/appStoreVersionLocalizations/{localization['id']}/appPreviewSets",
            {"include": "appPreviews"},
        )
        for item in previews:
            count = len(item.get("relationships", {}).get("appPreviews", {}).get("data", []))
            print(f"  · {item['attributes']['previewType']} previews: {count}")

    for language in LANGUAGES:
        if language not in seen:
            report.problem(f"version {version_string} has no {language} localization")


def check_app_info(api: AppStoreConnect, app_id: str, report: Report) -> None:
    infos = all_pages(api, f"/v1/apps/{app_id}/appInfos")
    # The one being edited is the one that is not live: a new version's name and subtitle
    # wait in it until the version ships.
    editable = [
        info for info in infos
        if (info["attributes"].get("appStoreState") or info["attributes"].get("state"))
        not in ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION", "REPLACED_WITH_NEW_INFO")
    ] or infos
    info = editable[0]
    state = info["attributes"].get("appStoreState") or info["attributes"].get("state")
    print(f"\n== App information ({state}) ==")
    seen = set()
    for localization in sorted(
        all_pages(api, f"/v1/appInfos/{info['id']}/appInfoLocalizations"),
        key=lambda item: item["attributes"]["locale"],
    ):
        attributes = localization["attributes"]
        locale = attributes["locale"]
        seen.add(language_of(locale))
        print(f"\n-- {locale} --")
        report.field(locale, "name", attributes.get("name"), INFO_LIMITS["name"], True)
        report.field(locale, "subtitle", attributes.get("subtitle"), INFO_LIMITS["subtitle"], False)
        report.field(locale, "privacyPolicyUrl", attributes.get("privacyPolicyUrl"), None, True)
    for language in LANGUAGES:
        if language not in seen:
            report.problem(f"app information has no {language} localization (name and subtitle)")


def check_purchase(api: AppStoreConnect, app_id: str, report: Report) -> None:
    purchases = all_pages(api, f"/v1/apps/{app_id}/inAppPurchasesV2")
    purchase = next((p for p in purchases if p["attributes"].get("productId") == PRODUCT_ID), None)
    if purchase is None:
        report.problem(f"no in-app purchase {PRODUCT_ID}")
        return
    print(f"\n== Purchase {PRODUCT_ID} ({purchase['attributes'].get('state')}) ==")
    seen = set()
    for localization in sorted(
        all_pages(api, f"/v2/inAppPurchases/{purchase['id']}/inAppPurchaseLocalizations"),
        key=lambda item: item["attributes"]["locale"],
    ):
        attributes = localization["attributes"]
        locale = attributes["locale"]
        seen.add(language_of(locale))
        print(f"\n-- {locale} ({attributes.get('state')}) --")
        report.field(locale, "name", attributes.get("name"), PURCHASE_LIMITS["name"], True)
        report.field(locale, "description", attributes.get("description"), PURCHASE_LIMITS["description"], True)
    for language in LANGUAGES:
        if language not in seen:
            # Not fatal: without one, the store shows the English name on that storefront.
            print(f"  · the purchase has no {language} localization; the English name is shown there")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--version", required=True, help="The version string, e.g. 1.6.0")
    args = parser.parse_args(argv)

    try:
        api = AppStoreConnect(
            os.environ["APP_STORE_CONNECT_API_KEY_ID"],
            os.environ["APP_STORE_CONNECT_ISSUER_ID"],
            os.environ["APP_STORE_CONNECT_API_KEY_CONTENT"],
        )
    except KeyError as missing:
        print(f"error: {missing.args[0]} is not set", file=sys.stderr)
        return 2

    report = Report()
    try:
        apps = all_pages(api, "/v1/apps", {"filter[bundleId]": BUNDLE_ID})
        if not apps:
            print(f"error: no app with bundle id {BUNDLE_ID}", file=sys.stderr)
            return 2
        app_id = apps[0]["id"]
        check_version(api, app_id, args.version, report)
        check_app_info(api, app_id, report)
        check_purchase(api, app_id, report)
    except Failure as error:
        print(f"error: {error}", file=sys.stderr)
        return 2
    finally:
        api.close()

    print()
    if report.problems:
        print(f"{len(report.problems)} problem(s):")
        for problem in report.problems:
            print(f"  - {problem}")
        return 1
    print(f"Listing for {args.version} looks complete in every language.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
