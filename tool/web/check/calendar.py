"""Reads calendar files the strict way: two parsers, and the rules of RFC 5545.

    python3 calendar.py first.ics second.ics ...

Files that follow each other must keep the UIDs of the entries that stayed and
count SEQUENCE up. Needs icalendar and vobject.
"""

import re
import sys

import icalendar
import vobject


def check(path, before):
    raw = open(path, 'rb').read()
    problems = []
    if re.search(rb'(?<!\r)\n', raw) or not raw.endswith(b'\r\n'):
        problems.append('line ends are not CRLF')
    if any(len(line) > 75 for line in raw.split(b'\r\n')):
        problems.append('a line is longer than 75 bytes')
    raw.decode('utf-8')
    calendar = icalendar.Calendar.from_ical(raw)
    if calendar.errors:
        problems.append(f'icalendar: {calendar.errors}')
    for needed in ('version', 'prodid'):
        if needed not in calendar:
            problems.append(f'{needed} is missing')
    other = list(vobject.readComponents(raw.decode('utf-8'), validate=True))
    events = {}
    for event in calendar.walk('VEVENT'):
        if event.errors:
            problems.append(f'icalendar: {event.errors}')
        uid = str(event['uid'])
        if uid in events:
            problems.append(f'{uid} is there twice')
        events[uid] = (int(event['sequence']), str(event['status']))
        for needed in ('dtstamp', 'dtstart', 'summary'):
            if needed not in event:
                problems.append(f'{uid}: {needed} is missing')
        alarms = event.walk('VALARM')
        if event['status'] != 'CANCELLED' and len(alarms) != 1:
            problems.append(f'{uid}: {len(alarms)} alarms')
        if re.search('cycle|period|pill|ovul|fertil', event.to_ical().decode(), re.I):
            problems.append(f'{uid}: says what it is about')
    if len(events) != len(other[0].vevent_list):
        problems.append('the parsers do not agree')
    for uid, (sequence, _) in events.items():
        if uid in before and sequence <= before[uid][0]:
            problems.append(f'{uid}: SEQUENCE did not go up')
    gone = [u for u, (_, status) in before.items() if status != 'CANCELLED' and u not in events]
    if gone:
        problems.append(f'{len(gone)} entries were neither kept nor taken back')
    cancelled = sum(status == 'CANCELLED' for _, status in events.values())
    print(f'{path}: {len(events)} entries, {cancelled} taken back, '
          f'{len(set(events) & set(before))} known from before. {"; ".join(problems) or "fine"}')
    return events, problems


def main():
    failed, before = False, {}
    if len(sys.argv) < 2:
        return 'no files'
    for path in sorted(sys.argv[1:]):
        if path.endswith('-1.ics'):
            before = {}
        before, problems = check(path, before)
        failed |= bool(problems)
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
