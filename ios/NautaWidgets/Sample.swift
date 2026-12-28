import Foundation

/// What the widget gallery shows before the app has written anything.
/// Made with tool/widget_sample.dart.
enum Sample {
  static let data: WidgetData? = {
    guard var data = WidgetStore.decode(Data(json.utf8)) else { return nil }
    data.moveToToday()
    return data
  }()

  private static let json = #"""
{
 "version": 1,
 "rtl": false,
 "pro": true,
 "light": {
  "background": 4294966776,
  "ink": 4280097572,
  "soft": 4284373609,
  "line": 4293057227,
  "accent": 4284173552,
  "onAccent": 4294967295,
  "warning": 4289029642,
  "danger": 4291045422
 },
 "dark": {
  "background": 4279900450,
  "ink": 4293913588,
  "soft": 4289899965,
  "line": 4281281850,
  "accent": 4289174783,
  "onAccent": 4279308312,
  "warning": 4294094924,
  "danger": 4294937229
 },
 "labels": {
  "today": "Today",
  "upcoming": "Coming up",
  "habits": "Habits",
  "my_day": "My day",
  "note": "Note",
  "voice": "Voice",
  "task": "Task",
  "scan": "Scan",
  "nothing_next_body": "Tasks and events with a date show here.",
  "free_body": "Enjoy it, or tap to add something.",
  "week": "Last 7 days",
  "focus": "Focus",
  "minutes": "min",
  "pro_title": "Part of Genius",
  "pro_body": "Your day, progress and habits in one place. Tap to see the plans."
 },
 "past": [
  {
   "date": "2026-12-21",
   "letter": "M",
   "done": 3,
   "focus": 0
  },
  {
   "date": "2026-12-22",
   "letter": "T",
   "done": 5,
   "focus": 0
  },
  {
   "date": "2026-12-23",
   "letter": "W",
   "done": 2,
   "focus": 0
  },
  {
   "date": "2026-12-24",
   "letter": "T",
   "done": 7,
   "focus": 0
  },
  {
   "date": "2026-12-25",
   "letter": "F",
   "done": 4,
   "focus": 0
  },
  {
   "date": "2026-12-26",
   "letter": "S",
   "done": 6,
   "focus": 0
  }
 ],
 "days": [
  {
   "date": "2026-12-27",
   "letter": "S",
   "done": 2,
   "focus": 75,
   "weekday": "Sunday",
   "short": "Sun",
   "day": 27,
   "title": "Sunday, December 27",
   "open": 4,
   "total": 6,
   "summary": "4 left",
   "items": [
    {
     "id": "sample-0",
     "title": "Finish the Flutter project",
     "when": "2:00 PM",
     "kind": "task",
     "priority": 3,
     "done": false,
     "late": false
    },
    {
     "id": "sample-1",
     "title": "Call the dentist",
     "when": "4:30 PM",
     "kind": "task",
     "priority": 2,
     "done": false,
     "late": false
    },
    {
     "id": "sample-2",
     "title": "Dinner with Mona",
     "when": "8:00 PM",
     "kind": "event",
     "priority": 0,
     "done": false,
     "late": false
    },
    {
     "id": "sample-5",
     "title": "Read 10 pages",
     "when": "",
     "kind": "routine",
     "priority": 0,
     "done": false,
     "late": false,
     "streak": "7 in a row"
    },
    {
     "id": "sample-3",
     "title": "Pay the internet bill",
     "when": "",
     "kind": "task",
     "priority": 0,
     "done": true,
     "late": false
    }
   ],
   "next": [
    {
     "id": "sample-6",
     "title": "Buy groceries",
     "when": "Tomorrow · 11:00 AM",
     "kind": "task",
     "priority": 0,
     "done": false,
     "late": false
    },
    {
     "id": "sample-7",
     "title": "Physics exam",
     "when": "Wednesday · 9:00 AM",
     "kind": "event",
     "priority": 3,
     "done": false,
     "late": false
    },
    {
     "id": "sample-8",
     "title": "Send the report",
     "when": "Friday",
     "kind": "task",
     "priority": 0,
     "done": false,
     "late": false
    }
   ]
  }
 ]
}
"""#
}
