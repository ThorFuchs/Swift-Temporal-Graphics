# Calendar sticker pilot

These nine original ImageGen PNGs are review fixtures for an optional calendar feature. They are outside SwiftPM targets. No entries are enabled for rendering. The current [TG09 grammar](../TG09-Diagram-Engine.md) rejects the proposed `stickers` key.

[Day and month input](https://github.com/ThorFuchs/Swift-Temporal-Graphics/issues/23) · [Offline selection](https://github.com/ThorFuchs/Swift-Temporal-Graphics/issues/24) · [Layout and export](https://github.com/ThorFuchs/Swift-Temporal-Graphics/issues/25) · [Functional studies](https://github.com/ThorFuchs/Swift-Temporal-Graphics/issues/26)

## Full R1 archive

[Browse the complete collection](https://github.com/ThorFuchs/Swift-Temporal-Graphics/blob/8abf52e0dac5b6f0c9911b8002bebf9f37d189a8/Design/Stickers/README.md) · [File inventory with SHA-256](https://github.com/ThorFuchs/Swift-Temporal-Graphics/blob/8abf52e0dac5b6f0c9911b8002bebf9f37d189a8/Design/Stickers/inventory.json) · [Verification script](https://github.com/ThorFuchs/Swift-Temporal-Graphics/blob/8abf52e0dac5b6f0c9911b8002bebf9f37d189a8/Tools/verify_sticker_archive.py)

The separate `archive/calendar-stickers-r1` branch contains all 105 original files from the review pack, including 81 PNGs. For local search, open `Design/Stickers/Galerie.html` in a checkout of that branch. Keep this archive out of the release branch. The semantic catalogue is still a plan. The calendar consumes only selected resources after admission.

## Executive Meetings

| One-to-one | Team sync | Workshop |
|:---:|:---:|:---:|
| ![One-to-one](Pilot/one-to-one.png) | ![Team sync](Pilot/team-sync.png) | ![Workshop](Pilot/workshop.png) |
| **Board meeting** | **Stand-up** | **Presentation** |
| ![Board meeting](Pilot/board-meeting.png) | ![Stand-up](Pilot/stand-up.png) | ![Presentation](Pilot/presentation.png) |
| **Conference** | **Offsite** | **Retrospective** |
| ![Conference](Pilot/conference.png) | ![Offsite](Pilot/offsite.png) | ![Retrospective](Pilot/retrospective.png) |

[Local file list and SHA-256 digests](Pilot/manifest.json) · [Source and processing notes](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Production/R1/P01/README.md) · [Original manifest](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Production/R1/P01/manifest.json) · [Size comparison](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Production/R1/P01/review/Executive-Meetings-size-proof.png)

The nine files are byte-for-byte copies of the 512 × 512 P01 candidates. P01 comes from a sheet with smaller source regions. Small-size checks, print, visual acceptance and rights/notice review remain open. No new usage rights are asserted here.

## Proposed input

[December example](day-and-month.proposed.json) marks one day and a month heading. Calendar layout decides where the graphics fit. Calendar documents identify artwork by motif, collection and revision. Local paths are confined to the review manifest.

```json
{
  "profile": "calendar.month-grid",
  "period": "2026-12",
  "locale": "de_DE",
  "stickers": [
    {
      "day": "2026-12-16",
      "sticker": {
        "motif": "meetings.team-sync",
        "collection": "business-studio",
        "revision": 1
      }
    },
    {
      "month": "2026-12",
      "sticker": {
        "motif": "meetings.conference",
        "collection": "business-studio",
        "revision": 1
      }
    }
  ]
}
```

## Remaining design sources

The [design repository](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Architecture.md) owns the [semantic catalogue](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/R1/catalog.json) and [selector schema](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/R1/selector.schema.json). Its [coverage index](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Production/R1/Wave-05/request-coverage.json) describes requested subjects. Each subject still needs a verified mapping and an individual admission decision.

| Study | Source |
|---|---|
| Project delivery, everyday life, celebrations and individual studies | [Wave 02](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Production/R1/Wave-02/manifest.json) |
| Customers, engineering, finance and research | [Wave 03](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Production/R1/Wave-03/manifest.json) |
| Home, care, learning, productivity and related packs | [Wave 04](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Production/R1/Wave-04/manifest.json) |
| Travel, seasons, animals and additional collections | [Wave 05](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Production/R1/Wave-05/manifest.json) |
| Ten planner packs | [Expansion R0](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Expansion/R0/manifest.json) |
| Labels, markers, trackers and tape | [Functional R0](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers/Functional/R0/Architecture.md) |

The upstream design repository remains the source of the archived studies. A calendar client should load only the individually admitted resources it needs.
