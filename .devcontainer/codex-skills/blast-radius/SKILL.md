---
name: blast-radius
description: Assess downstream risk when changing a shared API, schema, permission, configuration or data format.
---

Name the behavior callers must keep. Search both producers and consumers, including fixtures, stored data, background tasks and configuration defaults. Check whether old and new versions can coexist.

Test the highest-risk consumer with a realistic input. For permission changes include a denied case. Report affected callers, migration order if needed and any unverified assumptions.
