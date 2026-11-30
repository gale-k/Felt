# Decisions

## 0001. Native shared app target

Use one target for iPhone, iPad and native macOS, with iOS 18 and macOS 15 minimums. The minimums support modern SwiftUI navigation and the versioned SwiftData schema. The initial development environment is Xcode 27.0 (27A266a). A Watch app and system extensions will have their own target lifecycles.

## 0002. Local store, CloudKit-compatible model conventions

Open a local store explicitly. Adopt stable UUIDs, defaulted persistent attributes and explicit record references from the start. Enable private CloudKit mirroring only after the App ID, container and store migration have been prepared and multi-device behaviour can be tested.

## 0003. Historical observations are values

Capture definition details when an observation is recorded. Reuse the identifier across configuration changes for tracking identity. Preserve the old name, score and measurement configuration on existing observations, including archive or restore. This keeps individual readings intelligible even before their current definition is available on the device.

## 0004. Today is progressively disclosed

Put the mood check-in and quick actions first. Use data-driven cards and configurable visibility for summaries. The same repository feeds Today, Lately and Trace, so changes appear naturally across destinations.
