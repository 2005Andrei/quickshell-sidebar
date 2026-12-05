#!/usr/bin/env python3
"""Search Spotify's catalogue for the sidebar.

    spotify_search.py "query"      ->  {"results": [...]}  or  {"error": "..."}

Uses the Web API's client-credentials flow, which needs no login: create an
app at https://developer.spotify.com/dashboard and put its id and secret in
~/.config/sidebar/spotify.json:

    {"client_id": "...", "client_secret": "..."}

The access token (valid for an hour) is cached in ~/.cache/sidebar. Without
credentials it prints {"error": "no-credentials"} and the sidebar falls back
to opening the search in the Spotify app.
"""
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

HOME = os.path.expanduser("~")
CREDENTIALS = os.path.join(HOME, ".config", "sidebar", "spotify.json")
TOKEN_CACHE = os.path.join(HOME, ".cache", "sidebar", "spotify_token.json")
LIMIT = 12


def out(obj):
    print(json.dumps(obj))
    sys.exit(0)


def credentials():
    try:
        with open(CREDENTIALS) as f:
            data = json.load(f)
        cid, secret = data.get("client_id", "").strip(), data.get("client_secret", "").strip()
        return (cid, secret) if cid and secret else None
    except (OSError, ValueError):
        return None


def token(cid, secret):
    try:
        with open(TOKEN_CACHE) as f:
            cached = json.load(f)
        if cached.get("client_id") == cid and cached.get("expires", 0) > time.time() + 60:
            return cached["access_token"]
    except (OSError, ValueError, KeyError):
        pass

    auth = base64.b64encode(f"{cid}:{secret}".encode()).decode()
    req = urllib.request.Request(
        "https://accounts.spotify.com/api/token",
        data=b"grant_type=client_credentials",
        headers={"Authorization": "Basic " + auth, "Content-Type": "application/x-www-form-urlencoded"},
    )
    with urllib.request.urlopen(req, timeout=8) as r:
        data = json.load(r)

    os.makedirs(os.path.dirname(TOKEN_CACHE), exist_ok=True)
    tmp = TOKEN_CACHE + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump({"client_id": cid, "access_token": data["access_token"],
                   "expires": time.time() + data.get("expires_in", 3600)}, f)
    os.replace(tmp, TOKEN_CACHE)
    return data["access_token"]


def search(query, access):
    params = urllib.parse.urlencode({"q": query, "type": "track", "limit": LIMIT})
    req = urllib.request.Request("https://api.spotify.com/v1/search?" + params,
                                 headers={"Authorization": "Bearer " + access})
    with urllib.request.urlopen(req, timeout=8) as r:
        data = json.load(r)

    results = []
    for t in data.get("tracks", {}).get("items", []):
        if not t:
            continue
        images = (t.get("album") or {}).get("images") or []
        # smallest cover that is still at least 64px
        image = min((i for i in images if (i.get("width") or 0) >= 64), key=lambda i: i.get("width") or 0, default=None)
        results.append({
            "uri": t.get("uri", ""),
            "title": t.get("name", ""),
            "artist": ", ".join(a.get("name", "") for a in t.get("artists", [])),
            "album": (t.get("album") or {}).get("name", ""),
            "duration": round((t.get("duration_ms") or 0) / 1000),
            "explicit": bool(t.get("explicit")),
            "image": image.get("url", "") if image else "",
        })
    return results


def main():
    query = " ".join(sys.argv[1:]).strip()
    if not query:
        out({"results": []})
    creds = credentials()
    if not creds:
        out({"error": "no-credentials"})
    try:
        out({"query": query, "results": search(query, token(*creds))})
    except urllib.error.HTTPError as e:
        if e.code in (400, 401):
            # a stale or revoked token: drop it so the next try fetches a new one
            try:
                os.remove(TOKEN_CACHE)
            except OSError:
                pass
        out({"error": f"http {e.code}"})
    except (urllib.error.URLError, TimeoutError, OSError) as e:
        out({"error": "offline" if isinstance(e, urllib.error.URLError) else str(e)})


if __name__ == "__main__":
    main()
