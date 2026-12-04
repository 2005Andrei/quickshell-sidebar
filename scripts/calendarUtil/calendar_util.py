#!/usr/bin/env python3
"""Calendar backend for the quickshell sidebar.

Reads/writes the same vdir calendars khal uses (one .ics file per event), so
anything vdirsyncer syncs (iCloud, Google, Nextcloud...) shows up here, and
events added here get pushed back by vdirsyncer.

Only uses libraries khal already depends on (python-icalendar,
python-recurring-ical-events), so it runs on the system python.

  calendar_util.py list --from 2026-12-01 --to 2027-01-10
  calendar_util.py add --title "Dentist" --date 2026-12-05 --start 14:00 --end 15:00 --remind 15
  calendar_util.py add --kind reminder --title "Call mom" --date 2026-12-05 --start 18:30
  calendar_util.py delete --uid <uid>
"""

import argparse
import glob
import json
import os
import re
import shutil
import sys
import uuid
import zlib
from datetime import date, datetime, time, timedelta
from pathlib import Path
from zoneinfo import ZoneInfo

import icalendar
import recurring_ical_events

HOME = Path.home()
KHAL_CONFIG = HOME / ".config/khal/config"
DEFAULT_ROOT = HOME / ".local/share/khal/calendars"
TASKS_FILE = HOME / ".local/share/tasks/tasks.json"
LISTS_FILE = HOME / ".local/share/tasks/lists.json"
ERRANDS_FILE = HOME / ".local/share/errands/data.json"

# lists whose tasks are shown on the calendar as "today / this week / this month"
PERIOD_LISTS = {"day": "day", "daily": "day", "week": "week", "weekly": "week", "month": "month", "monthly": "month"}

# used when a calendar has no colour of its own (catppuccin, matches the sidebar).
# Skips mauve and blue: the calendar uses those for reminders and tasks.
# To pick one yourself, add `color = #rrggbb` under the calendar in khal's config.
PALETTE = ["#5d5fef", "#fab387", "#94e2d5", "#f38ba8", "#f9e2af", "#eba0ac"]


def local_tz():
    try:
        name = os.path.realpath("/etc/localtime").split("zoneinfo/", 1)[1]
        return ZoneInfo(name)
    except (IndexError, KeyError, ValueError):
        return datetime.now().astimezone().tzinfo


TZ = local_tz()


# ---------------------------------------------------------------- calendars

def read_khal_calendars():
    """Parse the [[name]] blocks of khal's config: path, type, color, readonly."""
    cals = []
    if not KHAL_CONFIG.exists():
        return cals
    section, current = None, None
    for raw in KHAL_CONFIG.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if re.match(r"^\[[^\[]", line):
            section = line.strip("[]").lower()
            current = None
            continue
        m = re.match(r"^\[\[(.+)\]\]$", line)
        if m and section == "calendars":
            current = {"name": m.group(1).strip(), "type": "calendar"}
            cals.append(current)
            continue
        m = re.match(r"^(\w+)\s*=\s*(.*)$", line)
        if m and current is not None:
            current[m.group(1).lower()] = m.group(2).strip().strip("\"'")
    return cals


def calendars():
    """List of {name, path, color, writable}. Expands `type = discover` globs."""
    out = []
    for c in read_khal_calendars():
        path = os.path.expanduser(c.get("path", ""))
        if not path:
            continue
        if c.get("type") == "discover":
            paths = sorted(p for p in glob.glob(path) if os.path.isdir(p))
        else:
            paths = [path]
        for p in paths:
            name = c["name"] if c.get("type") != "discover" else display_name(p)
            out.append({
                "name": name,
                "path": p,
                "color": c.get("color"),
                "writable": c.get("readonly", "").lower() not in ("true", "yes", "1"),
            })
    if not out and DEFAULT_ROOT.exists():
        out = [{"name": p.name, "path": str(p), "color": None, "writable": True}
               for p in sorted(DEFAULT_ROOT.iterdir()) if p.is_dir()]
    for i, c in enumerate(out):
        # vdirsyncer can store the server's colour in a `color` file next to the events
        color_file = Path(c["path"]) / "color"
        if not c["color"] and color_file.exists():
            c["color"] = color_file.read_text().strip()[:7] or None
        if not c["color"] or not c["color"].startswith("#"):
            # first calendar (your local one) gets the accent; the rest are keyed on
            # their name so they keep their colour when calendars are added
            c["color"] = PALETTE[0] if i == 0 else PALETTE[1 + zlib.crc32(c["name"].encode()) % (len(PALETTE) - 1)]
    return out


def display_name(path):
    f = Path(path) / "displayname"
    return f.read_text().strip() if f.exists() else Path(path).name


# ---------------------------------------------------------------- events

def to_local(value):
    """date stays date; datetimes become naive local time."""
    if isinstance(value, datetime):
        if value.tzinfo is None:
            return value
        return value.astimezone(TZ).replace(tzinfo=None)
    return value


def iso(value):
    if isinstance(value, datetime):
        return value.strftime("%Y-%m-%dT%H:%M")
    return value.isoformat()


def alarm_times(event, start, end):
    times = []
    for alarm in event.walk("VALARM"):
        trig = alarm.get("TRIGGER")
        if trig is None:
            continue
        dt = trig.dt
        if isinstance(dt, timedelta):
            related = trig.params.get("RELATED", "START").upper()
            base = end if related == "END" else start
            if isinstance(base, date) and not isinstance(base, datetime):
                base = datetime.combine(base, time(0))
            times.append(iso(base + dt))
        elif isinstance(dt, datetime):
            times.append(iso(to_local(dt)))
    return times


def list_events(start, end):
    events = []
    win_start = datetime.combine(start, time(0)).replace(tzinfo=TZ)
    win_end = datetime.combine(end, time(0)).replace(tzinfo=TZ)
    for cal in calendars():
        for f in glob.glob(os.path.join(cal["path"], "*.ics")):
            try:
                with open(f, "rb") as fh:
                    ical = icalendar.Calendar.from_ical(fh.read())
                occurrences = recurring_ical_events.of(ical).between(win_start, win_end)
            except Exception as e:  # one broken file shouldn't hide the rest
                print(f"skipping {f}: {e}", file=sys.stderr)
                continue
            for ev in occurrences:
                if ev.name != "VEVENT":
                    continue
                s = to_local(ev.get("DTSTART").dt)
                e = ev.get("DTEND")
                if e is not None:
                    e = to_local(e.dt)
                elif ev.get("DURATION") is not None:
                    e = s + ev.get("DURATION").dt
                else:
                    e = s if isinstance(s, datetime) else s + timedelta(days=1)
                all_day = not isinstance(s, datetime)
                kind = str(ev.get("X-SIDEBAR-KIND", "")).lower() or "event"
                events.append({
                    "uid": str(ev.get("UID", "")),
                    "title": str(ev.get("SUMMARY", "(no title)")),
                    "location": str(ev.get("LOCATION", "")),
                    "start": iso(s),
                    "end": iso(e),
                    "allDay": all_day,
                    "kind": kind,
                    "calendar": cal["name"],
                    "color": cal["color"],
                    "writable": cal["writable"],
                    "alarms": alarm_times(ev, s, e),
                })
    events.sort(key=lambda e: (e["start"][:10], not e["allDay"], e["start"]))
    return events


# ---------------------------------------------------------------- tasks

def load_json(path, default):
    try:
        with open(path) as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return default


def parse_ical_date(value):
    """Errands stores due dates like 20260330T170000 or 20260330."""
    if not value:
        return None
    try:
        if "T" in value:
            return datetime.strptime(value[:15], "%Y%m%dT%H%M%S")
        return datetime.strptime(value[:8], "%Y%m%d").date()
    except ValueError:
        return None


def list_tasks(start, end):
    """Tasks from the day/week/month lists, plus anything with a due date in range.

    tasks.json (what the sidebar edits) is the live state; Errands' data.json is
    only used for due dates, which the sidebar's copy doesn't keep.
    """
    lists = {l["uid"]: l["name"] for l in load_json(LISTS_FILE, [])}
    live = {t["uid"]: t for t in load_json(TASKS_FILE, []) if t.get("uid")}
    errands = load_json(ERRANDS_FILE, {}).get("tasks", [])
    for l in load_json(ERRANDS_FILE, {}).get("lists", []):
        lists.setdefault(l.get("uid"), l.get("name"))

    period = {"day": [], "week": [], "month": []}
    for t in live.values():
        if t.get("deleted"):
            continue
        key = PERIOD_LISTS.get(str(lists.get(t.get("list_uid"), "")).strip().lower())
        if key:
            period[key].append({"uid": t["uid"], "text": t.get("text", ""), "completed": bool(t.get("completed"))})

    due = []
    for t in errands:
        if t.get("deleted") or t.get("trash") or not t.get("due_date"):
            continue
        current = live.get(t.get("uid"), t)
        if current.get("deleted"):
            continue
        d = parse_ical_date(t["due_date"])
        if d is None:
            continue
        day = d.date() if isinstance(d, datetime) else d
        if start <= day < end:
            due.append({
                "uid": t["uid"],
                "text": current.get("text", t.get("text", "")),
                "due": iso(d),
                "allDay": not isinstance(d, datetime),
                "completed": bool(current.get("completed")),
                "list": lists.get(t.get("list_uid"), ""),
            })
    return {"period": period, "due": due}


# ---------------------------------------------------------------- commands

def cmd_list(args):
    start = date.fromisoformat(args.start)
    end = date.fromisoformat(args.end)
    cals = calendars()
    print(json.dumps({
        "events": list_events(start, end),
        "tasks": list_tasks(start, end),
        "calendars": [{k: c[k] for k in ("name", "color", "writable")} for c in cals],
        "defaultCalendar": default_calendar(cals),
        # set up by setup-sync.sh; the sidebar shows a sync button when true
        "syncConfigured": shutil.which("vdirsyncer") is not None and (HOME / ".config/vdirsyncer/config").exists(),
    }))


def default_calendar(cals):
    text = KHAL_CONFIG.read_text() if KHAL_CONFIG.exists() else ""
    m = re.search(r"^\s*default_calendar\s*=\s*(.+)$", text, re.M)
    names = [c["name"] for c in cals if c["writable"]]
    if m and m.group(1).strip() in names:
        return m.group(1).strip()
    return names[0] if names else None


def cmd_add(args):
    cals = calendars()
    name = args.calendar or default_calendar(cals)
    cal = next((c for c in cals if c["name"] == name and c["writable"]), None)
    if cal is None:
        sys.exit(f"no writable calendar named {name!r}")

    day = date.fromisoformat(args.date)
    ev = icalendar.Event()
    uid = str(uuid.uuid4())
    ev.add("UID", uid)
    ev.add("DTSTAMP", datetime.now(tz=ZoneInfo("UTC")))
    ev.add("SUMMARY", args.title)
    if args.location:
        ev.add("LOCATION", args.location)

    if args.kind == "reminder" or not args.allday:
        if not args.start:
            sys.exit("--start is required unless --allday")
        s = datetime.combine(day, time.fromisoformat(args.start)).replace(tzinfo=TZ)
        if args.kind == "reminder":
            e = s  # a point in time
        elif args.end:
            e = datetime.combine(day, time.fromisoformat(args.end)).replace(tzinfo=TZ)
            if e <= s:
                e += timedelta(days=1)  # e.g. 23:00 -> 01:00
        else:
            e = s + timedelta(hours=1)
        ev.add("DTSTART", s)
        ev.add("DTEND", e)
    else:
        ev.add("DTSTART", day)
        ev.add("DTEND", day + timedelta(days=1))

    if args.kind == "reminder":
        ev.add("X-SIDEBAR-KIND", "reminder")
        ev.add("CATEGORIES", "Reminder")

    reminders = args.remind if args.remind else ([0] if args.kind == "reminder" else [])
    for minutes in sorted(set(reminders)):
        if minutes < 0:
            continue
        alarm = icalendar.Alarm()
        alarm.add("ACTION", "DISPLAY")
        alarm.add("DESCRIPTION", args.title)
        alarm.add("TRIGGER", -timedelta(minutes=minutes))
        ev.add_component(alarm)

    ical = icalendar.Calendar()
    ical.add("PRODID", "-//quickshell sidebar//calendar_util//EN")
    ical.add("VERSION", "2.0")
    ical.add_component(ev)
    try:
        ical.add_missing_timezones()  # VTIMEZONE so iCloud/Google read the time right
    except AttributeError:
        pass

    path = Path(cal["path"])
    path.mkdir(parents=True, exist_ok=True)
    (path / f"{uid}.ics").write_bytes(ical.to_ical())
    print(uid)


def cmd_delete(args):
    for cal in calendars():
        if not cal["writable"]:
            continue
        for f in glob.glob(os.path.join(cal["path"], "*.ics")):
            with open(f, "rb") as fh:
                data = fh.read()
            if args.uid.encode() not in data:
                continue
            try:
                uids = {str(c.get("UID")) for c in icalendar.Calendar.from_ical(data).walk("VEVENT")}
            except ValueError:
                continue
            if args.uid in uids:
                os.remove(f)
                print(f)
                return
    sys.exit(f"no writable event with uid {args.uid}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)

    p = sub.add_parser("list")
    p.add_argument("--from", dest="start", required=True)
    p.add_argument("--to", dest="end", required=True)
    p.set_defaults(func=cmd_list)

    p = sub.add_parser("add")
    p.add_argument("--title", required=True)
    p.add_argument("--date", required=True)
    p.add_argument("--start")
    p.add_argument("--end")
    p.add_argument("--allday", action="store_true")
    p.add_argument("--kind", choices=["event", "reminder"], default="event")
    p.add_argument("--remind", type=int, action="append", help="minutes before start; repeatable")
    p.add_argument("--calendar")
    p.add_argument("--location")
    p.set_defaults(func=cmd_add)

    p = sub.add_parser("delete")
    p.add_argument("--uid", required=True)
    p.set_defaults(func=cmd_delete)

    args = ap.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
