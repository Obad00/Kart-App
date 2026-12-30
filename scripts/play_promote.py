"""Promeut une version du test interne à la production, sans la recompiler.

Usage : PLAY_JSON='…' python3 scripts/play_promote.py 543
S'arrête sans rien publier si la version n'est pas dans le test interne ou si
elle n'est pas plus récente que celle en production.
"""
import json
import os
import sys

BASE = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.kartapp.app/edits"


class Refused(Exception):
    pass


def call(session, method, path="", body=None):
    response = session.request(method, BASE + path, json=body, timeout=60)
    if response.status_code >= 300:
        raise Refused(f"Google Play a répondu {response.status_code} : {response.text[:300]}")
    return response.json()


def promote(session, version_code):
    if not version_code.isdigit():
        raise Refused("Le numéro de build doit être un nombre.")
    edit = call(session, "POST")["id"]

    def releases(track):
        return call(session, "GET", f"/{edit}/tracks/{track}").get("releases", [])

    tested = next((r for r in releases("internal") if version_code in r.get("versionCodes", [])), None)
    if tested is None:
        raise Refused(f"La version {version_code} n'est pas dans le test interne : rien n'a été publié.")
    live = [int(c) for r in releases("production") for c in r.get("versionCodes", [])]
    if live and int(version_code) <= max(live):
        raise Refused(f"La production est déjà en version {max(live)} : rien n'a été publié.")

    release = {"versionCodes": [version_code], "status": "completed"}
    for key in ("name", "releaseNotes"):
        if tested.get(key):
            release[key] = tested[key]
    call(session, "PUT", f"/{edit}/tracks/production", {"track": "production", "releases": [release]})
    call(session, "POST", f"/{edit}:commit")
    return release


if __name__ == "__main__":
    from google.auth.transport.requests import AuthorizedSession
    from google.oauth2 import service_account

    try:
        if not os.environ.get("PLAY_JSON"):
            raise Refused("Secret PLAY_STORE_SERVICE_ACCOUNT_JSON manquant.")
        credentials = service_account.Credentials.from_service_account_info(
            json.loads(os.environ["PLAY_JSON"]), scopes=["https://www.googleapis.com/auth/androidpublisher"])
        done = promote(AuthorizedSession(credentials), sys.argv[1].strip())
        print(f"Version {done['versionCodes'][0]} envoyée en production.")
    except Refused as error:
        print(f"::error::{error}")
        sys.exit(1)
