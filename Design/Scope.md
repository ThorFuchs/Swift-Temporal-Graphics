# Product scope

Status: product direction; detailed API and rendering contracts remain proposals.

## Purpose

Generate beautiful, self-contained, static temporal graphics for books, reports, posters, presentations and other authored artifacts. Own the semantics of civil calendar and clock projection; use native Swift and Foundation behind explicit calendar adapters.

The renderer observes established facts. It never schedules, allocates, optimizes or modifies them. A static timetable or published agenda is a visualization of supplied entries, not a planner.

## Four visual content modes

- structure: calendar geometry and labels; no observations required.
- highlight: one or more supplied temporal units or ranges; emphasis does not change cell geometry.
- annotation: bounded secondary icons, dots, symbols or short badges anchored to specific units; reserved geometry, stable ordering and explicit overflow.
- content: cells or entries have an explicit body for supplied text, symbols or other approved static graphics; measure content and lay out within a finite viewport.

Analytical encoding is a separate capability: explicit values, scales, aggregation and legends. It is not inferred from selection or annotation.

Each profile must advertise which modes it admits. Rich content is not a universal capability of compact calendars or clocks. A calendar can be rendered without selections, but needs a resolved visible extent. An analog or digital clock needs an established time; a comparative clock needs supplied local times or an explicit upstream conversion.

## Hard exclusions

No UI components, hit testing, selection state, editing, scrolling controls, drag and drop, event CRUD, reminders, live timers, system clock access, availability, free/busy, recurrence services, resource or capacity optimization, timesheets, project schedules, Gantt, dependency graphs, or implicit external data retrieval. Generic metric time-series charts belong to chart engines. Static export accessibility metadata is welcome; interactive controls are not.

Design quality is a first-class requirement: deliberate typography, hierarchy, spacing, print legibility, restrained ornament, and scalable vector output. Do not copy application chrome.
