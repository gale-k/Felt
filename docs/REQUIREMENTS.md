Felt - Personal Journal, Mood and Wellbeing Tracker

1. Project overview

Create a comprehensive native Apple application called Felt, inspired by the functionality of Daylio, including both its free and Premium features.

Felt is a private, single-user application being developed exclusively for my personal use. It is not intended for commercial distribution, public release or use by consumers.

There is no requirement to differentiate its functionality from competing applications for commercial reasons. Daylio should be treated as the primary functional reference, while Felt should have its own cohesive visual identity, implementation and additional functionality.

The application should combine:

* Mood tracking
* Emotion tracking
* Personal journaling
* Activity and lifestyle tracking
* Physical and mental wellbeing tracking
* Custom numerical measurements
* Habit tracking
* Goal management
* Personal memories
* Important life events
* Comprehensive statistics
* Behavioural correlations
* Apple Health integration

The primary objective is to make everyday logging exceptionally quick while providing comprehensive, meaningful long-term insights into my life.

The application should feel like a private space for reflection, rather than a clinical health dashboard or productivity application.

All functionality should be available without subscription restrictions.

⸻

2. Application identity and branding

Application name

Felt

Display the application name as felt. within the interface, using lowercase typography and a trailing full stop.

Use Felt as the formal application name in Xcode and system interfaces.

Primary tagline

Life, as it feels.

Brand personality

Felt should feel:

* Personal
* Calm
* Intimate
* Thoughtful
* Reflective
* Comforting
* Uncluttered
* Emotionally neutral
* Visually polished
* Quietly sophisticated

It should be welcoming regardless of whether the user is having a good or difficult day.

Avoid corporate wellness aesthetics, overly cheerful motivational language, childish illustrations and interfaces that resemble clinical questionnaires.

Named application sections

The following names are intentional parts of the application’s identity.

today.

One day at a time.

The daily dashboard, current wellbeing overview and primary entry point for logging.

lately.

Life, as it has been.

The journal, historical entries, calendars, memories, photographs and important life events.

Suggested interface copy:

* What’s been happening lately?
* A little look back.
* The moments that made up your days.

trace.

Every day leaves a trace.

The statistics, trends, behavioural patterns, health measurements, correlations and personal insights section.

Suggested interface copy:

* Find the patterns.
* Little things leave lasting traces.
* A closer look at how life has been feeling.

grow.

Small things add up.

The habits, goals, routines, achievements and personal progress section.

Suggested interface copy:

* Little by little.
* Progress at your own pace.
* Small steps still count.

log

The central quick-entry action for recording moods, emotions, activities, numerical measurements and journal entries.

This should be an action rather than an unnecessarily separate destination.

Use lowercase section headings with trailing full stops throughout the main interface.

Do not rename these sections to generic alternatives such as Journal, Statistics or Habits in the primary navigation. Generic descriptive labels may be used within secondary screens when they improve clarity and accessibility.

⸻

3. Visual design system

Establish a reusable design system before developing individual screens.

Colour direction

Use a soft, muted and customisable default palette.

Suggested starting accent colours:

Purpose	Colour
Felt identity	Muted lavender, #A18AB6
Lately	Sage green, #78998B
Trace	Dusty blue, #8798AF
Grow	Warm muted ochre, #B6A37D

Suggested default mood colours:

Mood	Colour
Rad	#83AD91
Good	#ADC493
Meh	#DCC58A
Bad	#D5A28A
Awful	#BE899B

These are initial design suggestions, not permanent restrictions. Adapt colours appropriately for dark mode and accessibility.

Typography and components

Use:

* Native Apple typography or suitable system font variations.
* Prominent lowercase section titles.
* Comfortable spacing.
* Rounded cards.
* Subtle borders.
* Thoughtful iconography.
* Restrained shadows.
* Clear visual hierarchy.
* Generous touch targets.
* Consistent reusable components.
* Meaningful but restrained animations.
* Haptic feedback where appropriate.

Use SwiftUI and native platform conventions while maintaining Felt’s individual personality.

Support modern Apple interface materials where appropriate, but do not sacrifice readability or usability for decorative effects.

Avoid excessive gradients, unnecessary glass effects, cluttered dashboards and aggressive accent colours.

Mood iconography

Create a cohesive, original set of expressive mood icons.

The default five moods should be easily distinguishable through facial expressions as well as colour.

Support alternative mood icon styles, including emojis and minimal line-based expressions.

Do not rely exclusively on colour to communicate mood.

Application icon

Create an original icon concept representing personal feelings, reflection and emotional wellbeing.

A muted lavender background with a minimal expressive heart or similarly understated symbol is a suitable starting direction.

Do not reuse Daylio’s proprietary artwork.

Support alternative application icons where platform APIs permit.

⸻

4. Technical requirements

Use the following native Apple technologies where appropriate:

* Swift
* SwiftUI
* SwiftData
* CloudKit
* Swift Charts
* HealthKit
* WidgetKit
* App Intents
* UserNotifications
* LocalAuthentication
* PhotosUI
* AVFoundation
* WatchConnectivity

Support:

* iPhone
* iPad
* Native macOS
* Apple Watch companion application

Inspect the installed Xcode version, SDKs, project configuration and deployment targets before selecting specific API implementations.

Use a modular architecture with clear separation between:

* Persistent data models
* Repository and persistence services
* Feature-specific views
* Shared UI components
* Analytics
* HealthKit integration
* Notifications
* Synchronisation
* Import and export
* Authentication
* Application preferences

The application must be local-first and usable offline.

Implement iCloud synchronisation between supported devices using an appropriate CloudKit-compatible architecture.

Design the persistence schema with synchronisation and migrations in mind from the beginning.

Do not include:

* Subscriptions
* In-app purchases
* Advertisements
* Premium feature restrictions
* External analytics
* Tracking identifiers
* Custom account registration
* Unnecessary third-party services
* External AI services

Use local processing for statistical insights.

⸻

5. Application navigation

iPhone

Use a primary navigation structure consisting of:

1. Today
2. Lately
3. Log - central quick-entry action
4. Trace
5. Grow

Use an appropriate sheet, overlay or dedicated entry flow for the Log action.

Settings should be accessible without occupying a primary navigation destination.

iPad and macOS

Use an adaptive sidebar-based navigation structure.

Expose relevant subsections where the available screen size permits.

Support appropriate macOS behaviour, including:

* Native keyboard shortcuts.
* Resizable windows.
* Sidebar navigation.
* Menu commands.
* Context menus.
* Appropriate keyboard and pointer interaction.
* Native file import and export.

Do not simply reproduce the iPhone interface at a larger size.

⸻

6. Today - Daily dashboard

Create a customisable dashboard that provides an immediate overview of the current day.

Include:

* Today’s date.
* A prominent mood check-in.
* Most recently recorded mood.
* Average daily mood.
* Today’s journal entry count.
* Today’s logged emotions.
* Today’s activities.
* Today’s numerical measurements.
* Outstanding habits.
* Completed habits.
* Goal progress.
* Selected Apple Health measurements.
* Upcoming important days.
* Current journaling streak.
* Recent journal entries.
* A preview of Lately.
* A preview of Trace.
* A preview of Grow.

Allow dashboard cards to be enabled, disabled and reordered.

Provide quick actions for:

* Log a mood.
* Write a note.
* Record a measurement.
* Complete a habit.
* Add a photograph.
* Record a voice memo.

The dashboard should be useful without requiring the user to view every available data category.

Use progressive disclosure to keep the default experience uncluttered.

Example heading:

How are you feeling?

Example supportive copy:

Whatever you feel, there’s room for it here.

⸻

7. Mood tracking

Implement a five-category underlying mood system:

Default mood	Underlying score
Rad	5
Good	4
Meh	3
Bad	2
Awful	1

Allow unlimited custom moods within each underlying category.

For example:

* Rad: Excited, euphoric, accomplished.
* Good: Happy, relaxed, content, hopeful.
* Meh: Neutral, bored, disconnected, tired.
* Bad: Anxious, frustrated, lonely, overwhelmed.
* Awful: Devastated, distressed, miserable.

These are editable starter examples.

Support:

* Custom mood names.
* Custom icons and emojis.
* Custom colours.
* Mood ordering.
* Mood category ordering.
* Changing a mood’s category.
* Favourite moods.
* Recently used moods.
* Archiving moods.
* Restoring moods.
* Replacing moods.
* Merging moods.
* Deleting moods with explicit historical-data handling.

Archived moods must remain visible in relevant historical entries.

Store stable identifiers and appropriate historical snapshots so that changes to mood names, categories or scores do not silently reinterpret existing journal data.

Provide a clear distinction between intentionally reclassifying historical records and simply changing future logging preferences.

⸻

8. Emotion tracking

Separate the overall mood from individual emotions.

A mood entry should contain one overall mood but may contain multiple simultaneous emotions.

Provide an editable emotion library covering:

* Happiness
* Excitement
* Contentment
* Relaxation
* Hopefulness
* Pride
* Motivation
* Calmness
* Gratitude
* Boredom
* Tiredness
* Loneliness
* Anxiety
* Overwhelm
* Frustration
* Irritability
* Anger
* Sadness
* Guilt
* Embarrassment
* Disappointment
* Numbness
* Confusion
* Stress
* Vulnerability

Allow unlimited custom emotions.

Support:

* Emotion groups.
* Custom names.
* Icons.
* Colours.
* Optional intensity measurements.
* Favourite emotions.
* Recently used emotions.
* Emotion ordering.
* Archiving and restoring emotions.
* Emotion merging.

Provide dedicated emotion statistics within Trace.

Do not automatically assume that a specific emotion is inherently positive or negative for every user.

⸻

9. Quick-entry workflow

The normal logging workflow should be:

1. Select an overall mood.
2. Optionally select emotions.
3. Optionally select activities.
4. Optionally record numerical measurements.
5. Optionally add notes, photographs or audio.
6. Save the entry.

Only the overall mood should be required for a standard mood entry.

Also support standalone journal entries, activity logs and measurement records without requiring a mood.

The user should be able to record a basic mood entry within a few taps.

Support:

* Multiple entries per day.
* Historical entries.
* Custom entry dates and times.
* Entry editing.
* Entry duplication.
* Entry deletion.
* Draft entries.
* Automatic draft preservation.
* Optional entry titles.
* Favourite entries.
* Pinned entries.
* Custom tags.
* Optional location information.
* Optional event associations.
* Individual entry sharing.
* Reusable entry templates.

Allow entry sections to be hidden, collapsed and reordered according to personal preferences.

Frequently used activities and emotions should be easy to access without navigating through large lists.

Include a configurable quick-log mode.

Do not unnecessarily force the user through every possible logging step.

⸻

10. Activities and lifestyle tracking

Implement a flexible activity system.

Activities are reusable categorical observations that can be attached to journal entries.

Provide editable starter activity groups.

Group	Example activities
Social	Friends, family, partner, alone time, socialising, quality time, arguments
Work and education	Work, university, lectures, studying, coursework, meetings, exams
Sleep	Good sleep, poor sleep, insomnia, naps, slept late, woke early
Exercise	Gym, walking, running, cycling, swimming, stretching
Food and drinks	Cooking, takeaway, breakfast, snacks, coffee, energy drinks, alcohol
Mental wellbeing	Therapy, meditation, mindfulness, relaxation, self-care
Physical wellbeing	Headache, fatigue, nausea, cramps, illness, pain, medication
Productivity	Cleaning, laundry, shopping, errands, procrastination
Hobbies	Reading, gaming, programming, drawing, creative projects
Entertainment	Music, films, television, podcasts
Environment	Sunshine, rain, cold weather, time outdoors
Travel and places	Home, university, travelling, holiday

These groups should be editable, removable and expandable.

Support:

* Unlimited activities and groups.
* Multiple activity selection.
* Custom activity names.
* Custom descriptions.
* Icons and colours.
* Collapsible groups.
* Favourite activities.
* Recently used activities.
* Frequently used activities.
* Activity ordering.
* Moving activities between groups.
* Archiving and restoring activities.
* Merging activities.
* Historical data preservation.
* Activity-specific notes where useful.
* Activity-linked habits.
* Individual activity statistics.
* Group-level statistics.

Use SF Symbols, emojis and optionally an original bundled icon library.

Avoid arbitrary limits.

⸻

11. Custom measurements and numerical scales

Create a general-purpose measurement system capable of storing quantitative information, rather than restricting all tracking to categorical activities.

Provide editable starter scales for:

* Energy
* Stress
* Anxiety
* Motivation
* Focus
* Productivity
* Sleep quality
* Physical pain
* Social energy
* Appetite
* Fatigue
* Confidence
* Irritability
* Overall wellbeing

Support multiple measurement types:

* Ordinal scales.
* Numeric values.
* Integer counters.
* Decimal quantities.
* Durations.
* Boolean observations.
* Categorical values.

Each measurement definition should support:

* Name.
* Description.
* Icon.
* Colour.
* Minimum and maximum values where applicable.
* Step size.
* Measurement unit.
* Custom endpoint labels.
* Intermediate labels.
* Display ordering.
* Preferred input method.
* Optional default value.
* Whether higher values are desirable, undesirable or neutral.

Examples:

* Stress: 0-10.
* Sleep quality: 1-5.
* Sleep duration: hours and minutes.
* Caffeine intake: milligrams.
* Pain: 0-10.
* Study time: minutes.
* Water intake: millilitres.

Provide slider, stepper, numeric and duration-based inputs as appropriate.

Support standalone measurements as well as measurements associated with journal entries.

Missing values must remain missing, not zero.

Changing a scale’s range or units must not silently corrupt historical measurements.

Use versioned measurement definitions or appropriate historical configuration snapshots.

Provide individual measurement histories, statistics and correlations within Trace.

⸻

12. Lately - Journal and memories

Lately is the historical and reflective part of Felt.

Provide subsections for:

* Journal
* Calendar
* Memories
* Gallery
* Important days
* Favourites

Journal timeline

Create a chronological feed of historical entries.

Support:

* Daily grouping.
* Weekly grouping.
* Monthly grouping.
* Yearly grouping.
* Compact and expanded display modes.
* Ascending and descending ordering.
* Expandable entries.
* Favourite entries.
* Pinned entries.
* Mood indicators.
* Activity and emotion tags.
* Measurement summaries.
* Photograph previews.
* Audio indicators.
* Important event associations.

Each entry should be editable directly from its detail view.

Search and filtering

Implement comprehensive search and filtering by:

* Date range.
* Overall mood category.
* Specific mood.
* Emotion.
* Emotion intensity.
* Activity.
* Activity group.
* Numerical measurement.
* Measurement range.
* Tags.
* Entry title.
* Note content.
* Entries containing photographs.
* Entries containing audio.
* Favourite status.
* Important day associations.

Allow multiple filters to be combined.

Provide relevant entry counts and summaries for filtered results.

Written journaling

Support both quick notes and extended diary entries.

Include:

* Headings.
* Bold.
* Italics.
* Underlining.
* Strikethrough.
* Bullet lists.
* Numbered lists.
* Checklists.
* Links.
* Paragraph formatting.
* Automatic saving.
* Word count.
* Character count.
* Distraction-free writing mode.
* Optional writing prompts.
* Custom journal fonts where appropriate.

Use a suitable persistent rich-text representation that supports reliable synchronisation and export.

Journal templates

Provide editable starter templates for:

* Gratitude journal.
* Morning reflection.
* Evening reflection.
* Daily review.
* Brain dump.
* Idea capture.
* To-do list.
* Weekly reflection.
* Monthly reflection.
* Therapy preparation.
* Positive experiences.
* Difficult experiences.
* Personal achievements.

Allow unlimited custom templates.

Templates should support structured headings, questions, placeholders, suggested activities and suggested measurements where practical.

Multimedia

Allow entries to contain:

* Photographs.
* Voice recordings.
* Drawings.
* Optional file attachments.

Photograph functionality should include:

* Camera capture.
* Photo library import.
* Multiple image selection.
* Image previews.
* Full-screen viewing.
* Captions.
* Attachment ordering.
* Attachment deletion.

Audio functionality should include:

* Recording.
* Playback.
* Pause and resume.
* Recording duration.
* Renaming.
* Multiple recordings.
* Deletion.

Use appropriate file storage for large attachments.

Ensure attachments are included correctly in synchronisation, backup, restoration and deletion workflows.

Avoid arbitrary subscription-style attachment restrictions, while applying sensible storage safeguards.

Photo gallery

Provide a chronological gallery of photographs attached to entries.

Support:

* Date grouping.
* Full-screen viewing.
* Image navigation.
* Filtering by mood, activity or date.
* Navigation to the original journal entry.
* Favourite photographs.

Memories

Include:

* On This Day.
* One week ago.
* One month ago.
* One year ago.
* Random historical entries.
* Favourite memories.
* Photo memories.
* Personal milestones.
* Monthly highlights.
* Annual highlights.

Allow individual entries, dates or categories to be excluded from automatic resurfacing.

Provide the option to disable memories entirely.

Do not automatically resurface difficult experiences without giving the user appropriate control.

⸻

13. Calendar and Year in Pixels

Integrate calendar functionality into Lately.

Support:

* Weekly calendar.
* Monthly calendar.
* Annual calendar.
* Year in Pixels.
* Custom date-range heatmaps.

Calendar days should optionally be coloured according to:

* Average mood.
* Most recent mood.
* Most positive mood.
* Most negative mood.
* Most frequently recorded mood.
* Selected emotion.
* Selected activity.
* Selected measurement.
* Habit completion.

Days without recorded data must be distinguishable from neutral mood days.

Selecting a date should display all associated entries, activities, measurements, habits and important events.

Allow retrospective entries to be created directly from the calendar.

Provide indicators for:

* Journal notes.
* Photographs.
* Audio recordings.
* Important days.
* Multiple daily entries.

Year in Pixels should support:

* Year selection.
* Interactive days.
* Custom colour palettes.
* Alternative data sources.
* Image export.
* PDF export.
* Shareable visual summaries.

⸻

14. Important days and life events

Include an important-day tracker within Lately.

Support:

* Birthdays.
* Anniversaries.
* Holidays.
* Appointments.
* Personal milestones.
* University milestones.
* Medication changes.
* Relationship milestones.
* Significant life changes.

Allow the user to create:

* Single-day events.
* Multi-day events.
* Recurring annual events.

Each event should support:

* Name.
* Description.
* Start date.
* Optional end date.
* Icon.
* Colour.
* Recurrence.
* Optional reminders.
* Associated journal entries.

Display upcoming countdowns and elapsed time since previous events.

Allow important days to appear on calendars, dashboards and statistical charts.

Within Trace, support comparisons of mood, activity and measurements before, during and after significant events.

⸻

15. Trace - Statistics and analytics

Trace should be a particularly comprehensive and polished part of Felt.

Its purpose is to help the user discover patterns in their life without requiring manual data analysis.

Provide subsections for:

* Overview.
* Moods.
* Emotions.
* Activities.
* Measurements.
* Health.
* Habits.
* Correlations.
* Reviews.

Date ranges

Support:

* Today.
* Yesterday.
* This week.
* Last week.
* This month.
* Last month.
* Last 7 days.
* Last 30 days.
* Last 90 days.
* Last 6 months.
* This year.
* Previous years.
* All time.
* Custom date ranges.

Allow comparisons between periods.

Mood statistics

Include:

* Average mood.
* Mood count.
* Mood distribution.
* Most common mood.
* Mood history.
* Mood trends.
* Moving averages.
* Mood variability and stability.
* Mood by weekday.
* Mood by time of day.
* Mood by month.
* Mood by season.
* Best and worst recorded periods.
* Positive mood streaks.
* Negative mood streaks.
* Mood-category-specific histories.
* Individual custom mood statistics.
* Comparison against previous periods.

Support both entry-weighted and day-weighted mood averages.

Clearly explain the difference between these calculations.

Activity statistics

Include:

* Total activity occurrences.
* Activity frequency.
* Activity frequency changes.
* Most frequently recorded activities.
* Individual activity history.
* Activity group statistics.
* Activity combinations.
* Activity trends.
* Activities associated with particular moods.
* Activity counts by mood.
* Mood distribution when an activity occurs.
* Average mood with an activity.
* Average mood without an activity.
* Longest recorded periods with an activity.
* Longest recorded periods without an activity.
* Activity occurrence by weekday.
* Activity occurrence by time of day.
* Activity heatmaps.

Emotion statistics

Include:

* Emotion frequency.
* Emotion distribution.
* Emotional intensity.
* Emotion trends.
* Frequently co-occurring emotions.
* Emotion and mood associations.
* Emotion and activity associations.
* Emotion and measurement associations.
* Emotional patterns by time of day and weekday.

Numerical measurement statistics

Include:

* Average.
* Median.
* Minimum.
* Maximum.
* Range.
* Standard deviation where appropriate.
* Measurement count.
* Moving averages.
* Trends.
* Distributions.
* Percentiles where appropriate.
* Period comparisons.
* Relationships with other measurements.
* Relationships with moods, emotions, activities and health data.

Display measurement units consistently.

Habit and goal statistics

Include:

* Overall habit completion rate.
* Individual completion rates.
* Current streaks.
* Longest streaks.
* Weekly consistency.
* Monthly consistency.
* Completion heatmaps.
* Missed habit history.
* Goal completion rates.
* Progress towards targets.
* Changes over time.

Journal statistics

Include:

* Total journal entries.
* Total words written.
* Average entry length.
* Longest entry.
* Entries containing photographs.
* Entries containing audio.
* Most frequently used tags.
* Most frequently used templates.
* Journaling streaks.
* Entry frequency by weekday.
* Entry frequency by time of day.

Visualisations

Use Swift Charts and other appropriate native drawing techniques to provide:

* Line charts.
* Area charts.
* Bar charts.
* Donut charts.
* Scatter plots.
* Calendar heatmaps.
* Stacked charts.
* Histograms.
* Correlation matrices.
* Rolling averages.
* Period comparison charts.

Support interactive chart inspection and zooming where appropriate.

Selecting a chart data point should reveal the underlying observations and, where useful, provide navigation to the original journal entries.

Allow selected charts to be exported as images or included in reports.

Do not display misleading statistics when there is insufficient data.

⸻

16. Trace - Correlation and personal insights engine

Implement a local statistical analysis engine.

This is a major distinguishing feature of Felt.

Allow comparisons between arbitrary compatible tracked variables.

Examples include:

* Mood and sleep.
* Mood and caffeine consumption.
* Mood and exercise.
* Mood and social activities.
* Mood and productivity.
* Mood and stress.
* Mood and physical symptoms.
* Mood and medication-related activities.
* Mood and habit completion.
* Emotions and numerical measurements.
* Health measurements and activities.
* Different numerical measurements.
* Significant life events and wellbeing.

Temporal analysis

Support:

* Same-entry associations.
* Same-day associations.
* Previous-day associations.
* Next-day associations.
* Configurable lag periods where meaningful.
* Before-and-after event comparisons.

For example, examine whether sleep recorded overnight is associated with mood or energy the following day.

Statistical methods

Use transparent and documented methods.

Where appropriate, support:

* Pearson correlation.
* Spearman rank correlation.
* Group mean and median comparisons.
* Frequency comparisons.
* Effect sizes.
* Sample counts.
* Moving averages.
* Descriptive confidence or evidence indicators.

Choose statistical methods according to the measurement type.

Do not apply numerical correlation methods indiscriminately to categorical variables.

Account for:

* Missing observations.
* Unequal group sizes.
* Multiple entries per day.
* Repeated observations.
* Potential confounding variables.
* Small sample sizes.
* Changes in tracking behaviour.
* Multiple comparisons.
* Time-series dependence.

Do not invent proprietary Daylio formulas. Implement independently documented statistical calculations.

Confidence indicators must have transparent definitions and must not imply statistical certainty unsupported by the available data.

Generated insights

Generate readable local insights, such as:

* Your average recorded mood was higher on days when you went for a walk.
* You recorded higher stress levels on weekdays than weekends.
* Shorter recorded sleep was associated with lower energy scores.
* Reading was more frequently recorded alongside positive moods.

Include the relevant date range, sample size and comparison values.

Distinguish association from causation.

Do not make diagnostic claims, medical recommendations or unsupported predictions.

Allow the user to open the underlying data for each insight.

Do not require an internet connection or external AI service.

⸻

17. Grow - Habits and routines

Grow should provide comprehensive habit tracking without making the user feel judged for missed habits.

Habits should be independent entities that may optionally be linked to activities or measurements.

Support:

* Daily habits.
* Weekly habits.
* Monthly habits.
* Specific weekday schedules.
* Flexible frequency targets.
* Custom recurring schedules.
* Quantity-based habits.
* Duration-based habits.
* Multiple completions per day.
* Positive habits to encourage.
* Habits representing behaviours to reduce or avoid.

Examples:

* Read for 30 minutes.
* Go to the gym three times per week.
* Take medication.
* Spend time outdoors.
* Complete a journal entry.
* Study for one hour.
* Drink a target amount of water.

Each habit should support:

* Name.
* Description.
* Icon.
* Colour.
* Category.
* Start date.
* Optional end date.
* Schedule.
* Target frequency.
* Target quantity.
* Measurement unit.
* Reminder configuration.
* Optional associated activities.
* Optional associated measurements.

Habit completion

Support manual completion and automatic completion based on associated records.

Prevent duplicate automatic completion when multiple matching entries are recorded.

Provide completion states:

* Completed.
* Partially completed.
* Skipped.
* Missed.
* Not scheduled.
* Paused.

Do not treat unscheduled days as missed habits.

Support retrospective completion editing.

Allow historical habit creation using previously recorded activities where appropriate.

Habit management

Include:

* Create.
* Edit.
* Reorder.
* Pause.
* Resume.
* Archive.
* Restore.
* Delete.
* Duplicate.

Habit statistics

Include:

* Current streak.
* Longest streak.
* Completion percentage.
* Total completions.
* Completion calendar.
* Weekly progress.
* Monthly progress.
* Missed habit history.
* Progress trends.
* Optional habit levels.

Habit levels should reflect accumulated progress rather than resetting entirely when a streak is broken.

Use supportive and neutral language.

⸻

18. Grow - Goals and personal progress

Implement longer-term goals separately from recurring habits.

Support:

* One-time goals.
* Numerical targets.
* Date-based goals.
* Milestone-based goals.
* Recurring targets.
* Activity-linked goals.
* Habit-linked goals.

Each goal should support:

* Name.
* Description.
* Category.
* Icon.
* Colour.
* Start date.
* Target date.
* Target value.
* Current progress.
* Milestones.
* Associated habits or activities.
* Status.
* Completion date.

Support active, completed, paused and archived goals.

Provide:

* Progress visualisations.
* Milestone completion.
* Completion history.
* Goal reminders.
* Historical progress editing.
* Goal statistics.

Achievements

Include optional achievements for:

* Journaling milestones.
* Accumulated habit completions.
* Personal goal completions.
* Long-term consistency.
* Significant personal milestones.

Avoid competitive leaderboards or punitive streak mechanics.

Allow achievements and streak displays to be disabled.

⸻

19. Apple Health integration

Felt should act as a central wellbeing and reflection hub capable of combining manually recorded experiences with compatible measurements already stored in Apple Health.

I already use separate personal applications, including Sipped for caffeine tracking and Tally for nutrition tracking.

Felt should not unnecessarily duplicate their core functionality.

Instead, use HealthKit to access compatible data written by these applications and other authorised sources.

Supported health data

Where supported by the installed SDK and explicitly authorised, investigate and implement reading:

* Sleep duration.
* Sleep stages.
* Steps.
* Walking and running distance.
* Workouts.
* Active energy expenditure.
* Resting heart rate.
* Heart rate variability.
* Respiratory rate.
* Mindful minutes.
* Caffeine intake.
* Water intake.
* Dietary energy.
* Relevant dietary measurements.
* Relevant symptom measurements.
* Other supported, user-selected health data types.

Allow each data category to be individually enabled or disabled.

Health functionality

Provide:

* Daily health summaries.
* Configurable Today dashboard cards.
* Health measurement histories.
* Health charts within Trace.
* Health and mood correlations.
* Health and emotion correlations.
* Health and activity correlations.
* Health and numerical measurement correlations.
* Appropriate source information.

Use read-only access by default.

Avoid duplicate counting where multiple applications or devices contribute overlapping health records.

Investigate optional writing of Apple State of Mind records where supported, subject to explicit user preferences and verified API capabilities.

Do not duplicate records already written by another application.

Privacy and technical limitations

Review current HealthKit capabilities, privacy requirements and data storage restrictions.

Do not automatically replicate raw HealthKit records into CloudKit or ordinary application backups.

HealthKit read-authorisation restrictions may prevent the application from distinguishing denied access from an absence of data. Do not claim to know permission states that HealthKit does not expose.

Distinguish genuine zero measurements from unavailable or missing observations wherever possible.

Health features must degrade gracefully on macOS and any other platform where relevant APIs or data are unavailable.

Do not fabricate health data.

⸻

20. Reviews and summaries

Provide daily, weekly, monthly and annual reviews within Trace.

Include relevant combinations of:

* Average mood.
* Mood distribution.
* Most frequently recorded emotions.
* Most frequently recorded activities.
* Habit completion.
* Goal progress.
* Changes in numerical measurements.
* Journal highlights.
* Favourite photographs.
* Important life events.
* Relevant health trends.

Include a Year in Review experience.

Allow reviews to be:

* Opened historically.
* Regenerated after historical data changes.
* Exported as PDF.
* Exported as shareable images.
* Customised to exclude sensitive information.

Use actual recorded data rather than invented motivational observations.

⸻

21. Reminders and notifications

Provide configurable local reminders for:

* Morning journaling.
* Evening reflections.
* Mood check-ins.
* Individual habits.
* Goals.
* Important days.
* Weekly reviews.
* Monthly reviews.
* Custom reminders.

Allow customisation of:

* Title.
* Message.
* Time.
* Weekdays.
* Repeat schedule.
* Associated habit.
* Associated journal template.

Support notification actions where practical.

Avoid reminding the user about a habit that has already been completed.

Allow notification previews and sensitive information to be hidden.

Do not impose subscription-style limits, but respect operating-system restrictions on scheduled notifications and background execution.

⸻

22. Apple Watch companion application

Implement a lightweight companion application.

Support:

* Quick mood logging.
* Emotion selection.
* Favourite activities.
* Recently used activities.
* Numerical scale entry.
* Habit completion.
* Voice recording.
* Today’s most recent mood.
* Today’s average mood.
* Today’s outstanding habits.
* Relevant complications.

Support temporary offline operation.

Ensure entries eventually synchronise with the primary application without creating duplicates.

Use stable identifiers and reliable synchronisation mechanisms.

Avoid requiring lengthy text input on Apple Watch.

Document any functionality requiring physical-device verification.

⸻

23. Widgets, Siri and Shortcuts

Implement WidgetKit widgets in appropriate supported sizes.

Suggested widgets:

* Today’s mood.
* Quick mood logging.
* Recent mood history.
* Weekly mood chart.
* Habit completion.
* Individual habit progress.
* Journaling streak.
* Numerical measurement.
* Important day countdown.
* Memories.
* Year in Pixels.

Support interactive widgets where available.

Provide App Intents for:

* Logging a mood.
* Logging an emotion.
* Logging an activity.
* Recording a measurement.
* Completing a habit.
* Creating a journal entry.
* Opening Today.
* Opening Lately.
* Opening Trace.
* Opening Grow.
* Opening a specific journal template.
* Retrieving selected summary information.

Support Siri and Shortcuts-based personal automations.

Sensitive widget and complication content should be configurable and optionally hidden.

⸻

24. Personalisation and accessibility

Provide extensive personalisation.

Support:

* Light mode.
* Dark mode.
* System appearance.
* Preset colour themes.
* Custom accent colours.
* Custom themes.
* Custom mood palettes.
* Alternative mood icon styles.
* Custom activity icons.
* Emoji selection.
* Custom journal fonts where appropriate.
* Dashboard card configuration.
* Entry workflow configuration.
* Chart appearance.
* Calendar colouring.
* Alternative application icons.

Include accessibility support for:

* VoiceOver.
* Dynamic Type.
* Sufficient colour contrast.
* Reduced motion.
* Colour-independent information.
* Keyboard navigation.
* Appropriate focus behaviour.
* Accessible chart summaries.

Store appearance preferences separately from historical tracking data.

⸻

25. Privacy and security

Treat all journal and wellbeing information as sensitive personal data.

Implement:

* Optional application locking.
* Face ID.
* Touch ID.
* Device authentication fallback.
* Optional application-specific passcode if implemented securely.
* Configurable automatic locking.
* Privacy protection when entering the background.
* Hidden notification previews.
* Configurable widget privacy.
* Secure authentication-related storage using Keychain.
* Appropriate platform file protection.

Do not transmit journal information to third-party services.

Do not include external telemetry or analytics.

Use Apple’s security and storage mechanisms appropriately.

Clearly distinguish application-level locking from actual database encryption and iCloud security.

Do not claim end-to-end encryption unless the implemented storage architecture genuinely provides it.

⸻

26. iCloud synchronisation

Implement reliable cross-device synchronisation.

Support synchronisation of appropriate application data, including:

* Journal entries.
* Mood definitions.
* Emotion definitions.
* Activities.
* Numerical measurement definitions.
* Measurement records.
* Habits.
* Habit completions.
* Goals.
* Important days.
* Templates.
* Eligible attachments.
* Appropriate preferences.

Handle:

* Offline creation and editing.
* Concurrent edits.
* Duplicate prevention.
* Synchronisation conflicts.
* Deletion propagation.
* Attachment consistency.
* Temporary iCloud unavailability.
* Disabled iCloud access.
* Account changes.
* Migration between schema versions.

Use stable record identifiers.

Provide an understandable synchronisation status interface without exposing unnecessary internal implementation details.

Plan the CloudKit-compatible data model from the beginning rather than retrofitting synchronisation after the application is complete.

Keep HealthKit-derived information subject to its separate privacy and storage requirements.

⸻

27. Backup, import and export

Synchronisation is not a substitute for backups.

Provide independent backup and restoration functionality.

Support:

* Manual complete backups.
* Automatic periodic backups where platform execution permits.
* Configurable backup retention.
* Backup validation.
* Backup previews.
* Restoration.
* Optional password-encrypted portable backups using established cryptographic mechanisms.
* Native Files integration.

Use a documented and versioned backup format.

Include eligible attachments in full backups.

Export formats

Support:

* JSON.
* CSV.
* PDF.
* Markdown.
* Plain text.
* Image exports for charts.

Allow exports of:

* All journal entries.
* Individual entries.
* Selected date ranges.
* Mood histories.
* Activity histories.
* Emotion histories.
* Numerical measurements.
* Habit histories.
* Goal histories.
* Important days.
* Photographs and audio attachments.
* Statistical summaries.

Include options to exclude sensitive information and attachments.

Daylio import

Investigate importing Daylio CSV exports so that historical Daylio information can be migrated into Felt.

Use verified documentation or genuine sample export files.

Do not assume undocumented formats.

Support:

* Import preview.
* Column mapping.
* Date format detection.
* Mood mapping.
* Activity mapping.
* Note preservation.
* Duplicate detection.
* Validation.
* Error reporting.
* Import summaries.

Investigate other Daylio backup formats only if sufficient verified format information is available.

Never silently discard unsupported data.

Also support importing previously exported Felt data.

⸻

28. Persistent data architecture

Design a suitable data model covering entities equivalent to:

* JournalEntry
* MoodCategory
* Mood
* Emotion
* EmotionGroup
* EmotionObservation
* Activity
* ActivityGroup
* MeasurementDefinition
* MeasurementDefinitionVersion
* MeasurementObservation
* JournalTemplate
* JournalTag
* Attachment
* Habit
* HabitSchedule
* HabitCompletion
* Goal
* GoalMilestone
* ImportantDay
* Reminder
* UserPreferences
* BackupMetadata

Adapt these names and relationships where technically appropriate.

Use:

* Stable UUIDs.
* Creation and modification timestamps.
* Explicit relationship handling.
* Appropriate historical snapshots.
* Model migrations.
* CloudKit-compatible schema design.
* Derived statistics rather than unnecessarily duplicated aggregates.

Account for:

* Archived definitions.
* Historical data preservation.
* Multiple daily entries.
* Missing measurements.
* Time zones.
* Daylight saving time.
* Calendar boundaries.
* Definition changes.
* Synchronisation conflicts.
* Data deletion.
* Attachment lifecycle management.

Clearly document how historical observations are affected by configuration changes.

⸻

29. Settings and management

Provide settings for:

* General preferences.
* Appearance.
* Dashboard configuration.
* Entry workflow.
* Mood management.
* Emotion management.
* Activity management.
* Measurement management.
* Journal templates.
* Habit preferences.
* Goals.
* Memories.
* Notifications.
* Apple Health.
* iCloud synchronisation.
* Privacy and authentication.
* Backup and restore.
* Import and export.
* Storage management.

Provide a storage overview showing approximate usage by:

* Journal data.
* Photographs.
* Audio recordings.
* Other attachments.
* Local backups.

Include a clearly labelled option to erase application data.

Protect destructive operations with explicit confirmation and appropriate authentication where necessary.

⸻

30. Interface copy and emotional design

Use thoughtful, understated interface language.

Suggested examples:

Felt

* Life, as it feels.
* Whatever you feel, there’s room for it here.
* How are you feeling?

Today

* One day at a time.
* A moment for yourself.
* How has today been?

Lately

* Life, as it has been.
* What’s been happening lately?
* A little look back.

Trace

* Every day leaves a trace.
* Find the patterns.
* A closer look.

Grow

* Small things add up.
* Little by little.
* Progress at your own pace.

Empty states

* A little space for whatever comes next.
* Nothing recorded yet.
* Your patterns will appear as you log more.
* There’s no rush.
* Your journal is yours to fill.

Use concise, descriptive language where clarity matters.

Avoid:

* Treating negative emotions as failures.
* Guilt-inducing reminders.
* Excessive celebration.
* Forced positivity.
* Implying that an unproductive day is a bad day.
* Pressuring the user to maintain streaks.
* Unnecessary motivational messages.

The application’s purpose is understanding and reflection, not judgement.

⸻

31. Testing and reliability

Include automated tests covering:

Core data

* Entry creation.
* Entry editing.
* Entry deletion.
* Historical entries.
* Multiple daily entries.
* Archived definitions.
* Historical data preservation.
* Data migrations.

Analytics

* Mood score calculations.
* Entry-weighted averages.
* Day-weighted averages.
* Activity statistics.
* Emotion statistics.
* Numerical measurement statistics.
* Missing-data handling.
* Correlation calculations.
* Insufficient-data thresholds.
* Date-range filtering.

Habits and goals

* Habit scheduling.
* Habit completion.
* Duplicate prevention.
* Streak calculations.
* Paused habits.
* Unscheduled days.
* Retrospective habit creation.
* Goal progress.

Calendar

* Time zones.
* Daylight saving time.
* Calendar boundaries.
* Leap years.
* Recurring events.

Storage and synchronisation

* Import and export round trips.
* Backup restoration.
* Duplicate detection.
* Synchronisation conflict handling.
* Deletion propagation.
* Attachment consistency.

Use representative preview data and optional development-only sample datasets.

Do not populate the real production database with fabricated journal entries or health measurements.

Build and test supported targets regularly.

Distinguish simulator verification from physical-device verification.

⸻

32. Implementation roadmap

Implement Felt incrementally.

Do not attempt to generate every feature simultaneously as incomplete placeholder screens.

Phase 1 - Foundation and visual identity

* Inspect the repository.
* Establish the Xcode project.
* Configure supported Apple platforms.
* Establish architecture.
* Design persistent models.
* Plan CloudKit compatibility.
* Establish the Felt design system.
* Implement the primary navigation.
* Implement the Today dashboard structure.
* Implement reusable cards, mood icons and UI components.

Phase 2 - Core logging

* Mood management.
* Emotion management.
* Activity management.
* Measurement definitions.
* Quick-entry workflow.
* Journal entry creation and editing.
* Historical entries.
* Local persistence.
* Initial Today dashboard functionality.
* Initial Lately journal timeline.

Phase 3 - Lately

* Rich-text journaling.
* Journal templates.
* Attachments.
* Audio recordings.
* Search and filtering.
* Favourites.
* Calendar.
* Year in Pixels.
* Photo gallery.
* Memories.
* Important days.

Phase 4 - Grow

* Habit management.
* Recurring schedules.
* Manual and automatic completion.
* Streaks.
* Goals.
* Milestones.
* Achievements.
* Reminders.
* Habit and goal statistics.

Phase 5 - Trace

* Mood analytics.
* Emotion analytics.
* Activity analytics.
* Measurement analytics.
* Interactive charts.
* Advanced filtering.
* Period comparisons.
* Correlation engine.
* Personal insights.
* Weekly, monthly and annual reviews.

Phase 6 - Synchronisation and Apple ecosystem

* Complete iCloud synchronisation.
* Verify cross-device consistency.
* HealthKit integration.
* Health analytics.
* iPad-specific layouts.
* Native macOS functionality.
* Apple Watch application.
* Widgets.
* App Intents.
* Siri and Shortcuts.

Validate synchronisation architecture in earlier phases wherever possible rather than postponing all synchronisation testing until this phase.

Phase 7 - Security and data portability

* Application locking.
* Privacy controls.
* Backup and restore.
* Daylio import.
* Felt import.
* JSON export.
* CSV export.
* PDF export.
* Markdown export.
* Data validation.

Phase 8 - Refinement

* Accessibility.
* Performance optimisation.
* Appearance customisation.
* Comprehensive testing.
* Interface consistency.
* Bug fixes.
* Reliability improvements.

Each phase should leave the application in a buildable and usable state.

⸻

33. Instructions for the coding agent

Before making substantial changes:

1. Inspect the repository and existing project configuration.
2. Determine whether this is a new project or an existing implementation.
3. Identify reusable components.
4. Inspect installed SDKs and deployment targets.
5. Identify required capabilities and entitlements.
6. Establish an implementation plan.
7. Design the persistent data architecture.
8. Create documentation and a persistent implementation checklist.

Create and maintain the following repository documentation where appropriate:

* README.md - Project overview and setup.
* AGENTS.md - Persistent coding-agent instructions.
* docs/REQUIREMENTS.md - Complete functional requirements from this specification.
* docs/ARCHITECTURE.md - Architecture and data model.
* docs/DESIGN.md - Visual identity, navigation and design system.
* docs/IMPLEMENTATION.md - Feature checklist and implementation progress.
* docs/TESTING.md - Test coverage and verification procedures.
* docs/DECISIONS.md - Significant technical decisions and their rationale.
* docs/KNOWN_ISSUES.md - Limitations, blockers and unresolved issues.

Preserve all requirements from this specification in the repository so that subsequent coding-agent sessions can continue development without losing context.

Track feature status using:

* Implemented and verified.
* Implemented but requiring physical-device testing.
* Partially implemented.
* In progress.
* Not started.
* Blocked.

Do not mark placeholder screens as completed features.

Do not claim that iCloud, HealthKit, notifications, widgets or Apple Watch functionality works unless it has been appropriately verified.

Document any required manual actions involving:

* Xcode configuration.
* Developer signing.
* Provisioning profiles.
* Apple Developer capabilities.
* iCloud containers.
* HealthKit permissions.
* Physical-device testing.

Make sensible technical decisions independently, but document significant choices.

Avoid destructive database changes.

Preserve existing functionality when introducing new features.

Do not stop after producing a plan. Begin implementation with the foundation and core functionality, then build and verify the application.

The final objective is a comprehensive, polished, private Apple application combining Daylio Premium’s functionality with Felt’s own identity, extensive personalisation, advanced analytics and native Apple ecosystem integration.

Felt. Life, as it feels.