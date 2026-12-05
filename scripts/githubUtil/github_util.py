#!/usr/bin/env python3
"""GitHub activity for the quickshell sidebar.

Uses the already-authenticated `gh` CLI, so private repositories you can see are
included and no token lives in this repo. One GraphQL call fetches the
contribution calendar plus the latest commits on the default branch of your
most recently pushed repositories; your own commits are kept, newest first.

    github_util.py            # print JSON and refresh the cache
    github_util.py --cached   # print the cache only (no network)

Cache: ~/.cache/sidebar/github.json
"""

import json
import subprocess
import sys
import time
from datetime import date, timedelta
from pathlib import Path

CACHE = Path.home() / ".cache" / "sidebar" / "github.json"
REPOS = 12
PER_REPO = 15
KEEP = 40

QUERY = """
query($repos: Int!, $per: Int!) {
  viewer {
    login
    name
    contributionsCollection {
      totalCommitContributions
      restrictedContributionsCount
      contributionCalendar {
        totalContributions
        weeks { contributionDays { date contributionCount contributionLevel } }
      }
    }
    repositories(first: $repos, orderBy: {field: PUSHED_AT, direction: DESC},
                 ownerAffiliations: [OWNER, COLLABORATOR, ORGANIZATION_MEMBER]) {
      nodes {
        nameWithOwner
        name
        isPrivate
        url
        primaryLanguage { name color }
        defaultBranchRef {
          target {
            ... on Commit {
              history(first: $per) {
                nodes {
                  oid
                  messageHeadline
                  committedDate
                  additions
                  deletions
                  url
                  author { user { login } }
                }
              }
            }
          }
        }
      }
    }
  }
}
"""

LEVELS = {"NONE": 0, "FIRST_QUARTILE": 1, "SECOND_QUARTILE": 2, "THIRD_QUARTILE": 3, "FOURTH_QUARTILE": 4}


def fetch():
    out = subprocess.run(
        ["gh", "api", "graphql", "-f", f"query={QUERY}", "-F", f"repos={REPOS}", "-F", f"per={PER_REPO}"],
        capture_output=True, text=True, timeout=30,
    )
    if out.returncode != 0:
        raise RuntimeError(out.stderr.strip() or "gh api failed")
    data = json.loads(out.stdout)
    if data.get("errors"):
        raise RuntimeError(data["errors"][0].get("message", "GraphQL error"))
    return data["data"]["viewer"]


def streaks(days):
    """Current streak (today may still be empty) and the longest run."""
    longest = run = 0
    for d in days:
        run = run + 1 if d["count"] > 0 else 0
        longest = max(longest, run)
    current = 0
    tail = list(reversed(days))
    if tail and tail[0]["count"] == 0 and tail[0]["date"] == date.today().isoformat():
        tail = tail[1:]
    for d in tail:
        if d["count"] == 0:
            break
        current += 1
    return current, longest


def shape(viewer):
    login = viewer["login"]
    cal = viewer["contributionsCollection"]["contributionCalendar"]
    days = [
        {"date": d["date"], "count": d["contributionCount"], "level": LEVELS.get(d["contributionLevel"], 0)}
        for w in cal["weeks"] for d in w["contributionDays"]
    ]
    current, longest = streaks(days)
    week_start = (date.today() - timedelta(days=(date.today().weekday() + 1) % 7)).isoformat()

    commits = []
    for repo in viewer["repositories"]["nodes"]:
        ref = repo.get("defaultBranchRef") or {}
        history = ((ref.get("target") or {}).get("history") or {}).get("nodes") or []
        lang = repo.get("primaryLanguage") or {}
        for c in history:
            who = ((c.get("author") or {}).get("user") or {}).get("login")
            if who and who != login:
                continue
            commits.append({
                "sha": c["oid"][:7],
                "title": c["messageHeadline"],
                "date": c["committedDate"],
                "url": c["url"],
                "repo": repo["name"],
                "repoFull": repo["nameWithOwner"],
                "private": repo["isPrivate"],
                "lang": lang.get("name") or "",
                "langColor": lang.get("color") or "#9d958f",
                "additions": c.get("additions") or 0,
                "deletions": c.get("deletions") or 0,
            })
    commits.sort(key=lambda c: c["date"], reverse=True)

    return {
        "login": login,
        "name": viewer.get("name") or login,
        "total": cal["totalContributions"],
        "commitsYear": viewer["contributionsCollection"]["totalCommitContributions"],
        "days": days,
        "streak": current,
        "longest": longest,
        "thisWeek": sum(d["count"] for d in days if d["date"] >= week_start),
        "bestDay": max((d["count"] for d in days), default=0),
        "commits": commits[:KEEP],
        "fetchedAt": int(time.time()),
        "error": "",
    }


def main():
    cached = json.loads(CACHE.read_text()) if CACHE.exists() else None
    if "--cached" in sys.argv:
        print(json.dumps(cached or {"error": "no cache yet"}))
        return
    try:
        result = shape(fetch())
    except Exception as e:  # keep showing the last good data, flag the failure
        result = dict(cached or {}, error=str(e)[:200])
        print(json.dumps(result))
        return
    CACHE.parent.mkdir(parents=True, exist_ok=True)
    tmp = CACHE.with_suffix(".tmp")
    tmp.write_text(json.dumps(result))
    tmp.replace(CACHE)
    print(json.dumps(result))


if __name__ == "__main__":
    main()
