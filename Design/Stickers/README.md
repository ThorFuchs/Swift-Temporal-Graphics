# Calendar stickers · R1 review archive

This branch holds a frozen copy of the calendar sticker studies for offline review. The collection is outside the package resources. Keep this archive separate from the release branch. The [integration proposal](https://github.com/ThorFuchs/Swift-Temporal-Graphics/pull/27) uses nine small examples.

**Start here.** Open [the contact sheet](Production/R1/P01/review/Executive-Meetings-R1.png), or open [Galerie.html](Galerie.html) locally from a checkout for a searchable gallery. The offline gallery is in German and supports English search terms and motif IDs. GitHub displays the HTML source.

| Material | Files | Review purpose |
|---|---:|---|
| [Executive Meetings](Production/R1/P01/README.md) | 12 PNGs | Nine individual candidates, source sheet, contact sheet and size comparison |
| [Wave 02](Production/R1/Wave-02/manifest.json) | 19 PNGs | Four pilot sheets and fifteen individual studies |
| [Wave 03](Production/R1/Wave-03/manifest.json) | 4 PNGs | Research, engineering, customers and finance |
| [Wave 04](Production/R1/Wave-04/manifest.json) | 7 PNGs | Personal and editorial subjects |
| [Wave 05](Production/R1/Wave-05/manifest.json) | 26 PNGs | Travel, seasons, animals, celebrations and additional variants |
| [Planner expansion](Expansion/R0/README.md) | 10 PNGs | 90 requested positions across ten sheets |
| [Functional resources](Functional/R0/Architecture.md) | 3 PNGs | Blank labels, trackers and tape |

The [catalogue](R1/catalog.json) tracks 360 motif IDs in 30 packs with four collections. [Requested positions](Production/R1/Wave-05/request-coverage.json) record generation intent. Visual correspondence, extraction, rights and notices, and admission for rendering require separate checks. No artwork is admitted by this archive. The current temporal JSON grammar rejects the proposed [day and month example](day-and-month.proposed.json).

## Provenance and verification

[Swift-Graphics-Design source](https://github.com/ThorFuchs/Swift-Graphics-Design/tree/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Design/Stickers) at `15d27ccc569bb18cfa3be6450ecacc14c1fdacab`. The [inventory](inventory.json) identifies 105 original files by repository-relative path, byte length, SHA-256 and Git blob ID. The [plan checker](https://github.com/ThorFuchs/Swift-Graphics-Design/blob/15d27ccc569bb18cfa3be6450ecacc14c1fdacab/Tools/verify_sticker_plan.py) comes from the same commit.

Run from the root of this archive branch with Python 3.

```sh
python3 Tools/verify_sticker_plan.py
python3 Tools/verify_sticker_archive.py
```

[JSON contract](https://github.com/ThorFuchs/Swift-Temporal-Graphics/issues/23) · [Offline provider](https://github.com/ThorFuchs/Swift-Temporal-Graphics/issues/24) · [Layout and export](https://github.com/ThorFuchs/Swift-Temporal-Graphics/issues/25) · [Functional resources](https://github.com/ThorFuchs/Swift-Temporal-Graphics/issues/26)
