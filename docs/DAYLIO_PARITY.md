# Daylio tracking parity audit

Reviewed 30 November 2026. This records the release-1 Daylio baseline and subsequent Felt additions and the Daylio evidence available for this review. It covers the requested inventory and additional options found in public sources. The complete current Daylio Premium inventory remains unverified.

## Evidence and scope

- The current App Store entry is Relaxio’s **Daylio Journal – Mood Tracker** (app ID 1194023242). Its release history confirms sliders for sleep, stress, energy and pain. The store listing also describes goals, advanced statistics and exports. [Daylio on the App Store](https://apps.apple.com/us/app/daylio-journal-mood-tracker/id1194023242)
- Daylio’s documentation confirms five overall mood levels, activities, challenges and goals, writing templates, and Premium feature categories. Its sleep article confirms a predefined Sleep group. The documentation does not publish a complete preset inventory by platform or subscription. [Daylio overview](https://daylio.net/) · [Knowledge Base](https://daylio.net/faq/) · [Sleep group](https://daylio.net/better-sleep-habits/) · [Premium features](https://daylio.net/faq/docs/daylio-faq/about/daylio-premium-features/)
- The published Daylio entry screenshot shows three sleep quality options, early bedtime, food categories, family, friends and several hobbies. Its translated labels confirm the concepts and can differ from the latest English wording. [TU Wien, figure 3.1](https://repositum.tuwien.at/bitstream/20.500.12708/222128/1/Aigner%20Christoph%20-%202025%20-%20Towards%20Semantic%20Interoperability%20for%20Behavior%20Change...pdf#page=70)
- Archived screenshots show several historical Daylio choices, including an explicit good meal activity. The onboarding screenshots show goal suggestions and starter group choices. The screenshots establish that the options existed in those builds. [NordBo Nyt, pp. 29–31](https://nordbo.dk/UserFiles/NordBo%20Nyt/Nord-Bo_Nyt_Sommer_2018_nr_30.pdf#page=29) · [Stanford, Daylio onboarding](https://web.stanford.edu/class/cs147/projects/DesignforMentalWellbeing/Kyro/assets/assignments/A4_Concept%20Video/A4_concept_video.pdf#page=6)
- ScreensDesign’s accessible descriptions identify Add Group or Scale, Food suggestions, archive controls, writing templates, and several important-day categories. Setapp describes the general workflow without enumerating the library. A historical third-party group map and archived community reports inform the candidate group and scale rows. They do not establish current platform availability or preset status. [ScreensDesign](https://screensdesign.com/apps/daylio-journal-daily-diary/) · [Setapp review](https://setapp.com/lifestyle/best-mood-tracking-apps) · [Historical group map](https://coggle.it/diagram/Yjq3TFhHPaPgJbQ6/t/daylio) · [Scale examples](https://www.reddit.com/r/Daylio/comments/1pqy46a/how_are_you_using_the_new_sliders_so_far/) · [Sleep time scale](https://www.reddit.com/r/Daylio/comments/1w52o6f/sleep_time_scale/) · [Scale types and Flow focus](https://www.reddit.com/r/Daylio/comments/1p03xpl/sliders_finally_coming_to_daylio/) · [Caffeine scale example](https://www.reddit.com/r/Daylio/comments/1t7noat/scales_long_term/)
- The audit used official material and published screenshots of the running app. A clean installation with a live Premium subscription was unavailable. The locked ScreensDesign image set and the separate important-day screenshot could not be inspected. [Important day review](https://appsreviewnest.com/app-review/daylio-app-review-a-helpful-tool-for-mood-tracking-and-journaling/)

The [bundled catalogue](../Felt/Data/StarterTrackingCatalogue.json) uses `verifiedDaylio` for a concept visible in a Daylio screenshot or named in official material, `unverifiedDaylio` for a requested or reported candidate, and `originalFelt` for Felt starters and additions. Group placement and exact spelling may still be uncertain when the option itself is verified. The per-placement evidence below records that distinction. The first eight activity groups are seeded, and catalogue version 3 carries existing starter choices into Places, Travel and Weather. Open **Add Group** to enable any subset of an optional group, including Moon. Lunar phases are observations.

## Adjacent tracking features

| Daylio group | Daylio option | Felt definition or behaviour | Verification source | Implementation status |
| --- | --- | --- | --- | --- |
| Mood | Rad, Good, Meh, Bad, Awful | Five overall moods with custom variants | Published onboarding screenshots and official mood documentation | Existing |
| Goals | Short exercise, Sleep 8 hours, Drink water, No sweets | Grow suggestions that prefill a daily habit | Stanford onboarding screenshots | Available |
| Goals | No smoking | Grow daily habit suggestion | Daylio goal FAQ | Available |
| Challenges | Better Sleep and Happy Couple | Original Felt suggestions to go to bed early and make time together | Daylio’s sleep and relationship articles confirm the challenges | Daily habit suggestions |
| Goals | Repetition, reminders, activity-linked completion, challenge schedules, success rate and progress levels | Grow’s manually completed daily habits and existing history | Daylio goal FAQ | Partial |
| Writing Templates | Gratitude Entry, Idea, To-Do List, Night Brain Dump | Gratitude, Idea, To-do list, Night brain dump with original Felt prompts | Daylio note tutorial | Available |
| Writing Templates | Self-Reflection | Daily reflection | ScreensDesign public screen description | Available |
| Writing Templates | Custom templates | Create, edit, delete and insert reusable plain-text templates in Settings and the journal editor | Daylio note tutorial and Premium feature list | Available |
| Important Days | Birthday, Relationship, Work, Travel | Suggested labels on the entry | Public screen descriptions and Birthday review example | Entry labels available |
| Important Days | Reusable events, annual dates and reminders | Entry date/time and optional label | Daylio Premium FAQ and event review | Reusable events and reminders open |
| Scales | Named points, numerical ranges, units and scale-specific statistics | Configurable numeric measurements and averages in Trace | App Store release notes, ScreensDesign and public beta examples | Numeric values available. Named points and scale-specific statistics open |
| Library | Archive and optional presets | Archive or restore definitions and groups. Add Group previews available starter options | ScreensDesign public descriptions | Available for the documented library |
| Premium | Full subscription inventory, additional icon artwork, advanced reporting, backups and other benefits | Individual system icons, emoji, local journal storage and existing Trace features | Daylio Premium FAQ | Full product parity open |

[Daylio goals](https://daylio.net/faq/docs/daylio-faq/tutorials/setting-up-goals/) · [Daylio note templates](https://daylio.net/faq/docs/daylio-faq/tutorials/add-note-to-entry/) · [Happy Couple challenge](https://daylio.net/how-to-be-happy-in-a-relationship/) · [Important Days screen descriptions](https://screensdesign.com/apps/daylio-journal-daily-diary/)

## Activity, emotion and measurement inventory

Where a label maps to an existing Felt definition, its name or alias resolves to the same record. For example, **Bad sleep** reuses the stock **Poor sleep** UUID and accepts the old label in search. Existing custom labels, historical observations and legacy duplicates are retained. A shared activity is selectable in each enabled group while Trace receives one observation ID.

| Daylio or requested group | Daylio or requested option | Felt definition | Verification source | Implementation status |
| --- | --- | --- | --- | --- |
| Sleep | Good sleep | Good sleep | TU Wien screenshot · Figure 3.1 | Seeded |
| Sleep | Medium sleep | Medium sleep | TU Wien screenshot · Figure 3.1 | Seeded |
| Sleep | Bad sleep | Bad sleep | TU Wien screenshot · Figure 3.1 | Seeded |
| Sleep | Sleep early | Early bedtime | TU Wien screenshot · Figure 3.1 | Seeded |
| Sleep | Sleep late | Late bedtime | Requested baseline · preset status unconfirmed | Seeded |
| Sleep | Woke up early | Woke early | Requested baseline · preset status unconfirmed | Seeded |
| Sleep | Slept in | Slept late | Requested baseline · preset status unconfirmed | Seeded |
| Sleep | Nap | Naps | Felt extension / existing Felt library | Seeded |
| Sleep | Insomnia | Insomnia | Felt extension / existing Felt library | Seeded |
| Sleep | Restless sleep | Restless sleep | Felt extension / existing Felt library | Seeded |
| Sleep | Interrupted sleep | Interrupted sleep | Felt extension / existing Felt library | Seeded |
| Sleep | Nightmares | Nightmares | Felt extension / existing Felt library | Seeded |
| Sleep | Good dreams | Good dreams | Felt extension / existing Felt library | Seeded |
| Sleep | No sleep | No sleep | Felt extension / existing Felt library | Seeded |
| Sleep | Overslept | Overslept | Felt extension / existing Felt library | Seeded |
| Sleep | Felt rested | Felt rested | Felt extension / existing Felt library | Seeded |
| Health | Exercise | Exercise | Requested baseline · preset status unconfirmed | Seeded |
| Health | Eat healthy | Healthy food | ScreensDesign public screen description | Seeded |
| Health | Drink water | Drank water | Requested baseline · preset status unconfirmed | Seeded |
| Health | Walk | Walking | ScreensDesign public screen description | Seeded |
| Health | Sport | Sport | TU Wien screenshot shows Sport under Hobbies · shared Health placement in Felt | Seeded |
| Health | Gym | Gym | Felt extension / existing Felt library | Seeded |
| Health | Run | Running | Requested baseline · preset status unconfirmed | Seeded |
| Health | Cycling | Cycling | Felt extension / existing Felt library | Seeded |
| Health | Swimming | Swimming | Felt extension / existing Felt library | Seeded |
| Health | Stretching | Stretching | Felt extension / existing Felt library | Seeded |
| Health | Yoga | Yoga | Felt extension / existing Felt library | Seeded |
| Health | Rest day | Rest day | Felt extension / existing Felt library | Seeded |
| Health | Took medication | Medication | Felt extension / existing Felt library | Seeded |
| Health | Took vitamins | Took vitamins | Felt extension / existing Felt library | Seeded |
| Health | Medical appointment | Medical appointment | Felt extension / existing Felt library | Seeded |
| Health | Feeling ill | Illness | Felt extension / existing Felt library | Seeded |
| Health | Headache | Headache | Felt extension / existing Felt library | Seeded |
| Health | Physical pain | Pain | Felt extension / existing Felt library | Seeded |
| Health | Fatigue | Fatigue | Felt extension / existing Felt library | Seeded |
| Hobbies | Movies | Films | TU Wien screenshot shows a combined cinema and TV choice · historical English screenshot shows movies | Seeded |
| Hobbies | Read | Reading | TU Wien screenshot · Figure 3.1 | Seeded |
| Hobbies | Gaming | Gaming | TU Wien screenshot · Figure 3.1 | Seeded |
| Hobbies | Sport | Sport | TU Wien screenshot · Figure 3.1 | Seeded |
| Hobbies | Relax | Relaxation | TU Wien screenshot · Figure 3.1 | Seeded |
| Hobbies | Music | Music | Felt extension / existing Felt library | Seeded |
| Hobbies | Television | Television | Felt extension / existing Felt library | Seeded |
| Hobbies | Programming | Programming | Felt extension / existing Felt library | Seeded |
| Hobbies | Drawing | Drawing | Felt extension / existing Felt library | Seeded |
| Hobbies | Painting | Painting | Felt extension / existing Felt library | Seeded |
| Hobbies | Photography | Photography | Felt extension / existing Felt library | Seeded |
| Hobbies | Writing | Writing | Felt extension / existing Felt library | Seeded |
| Hobbies | Podcasts | Podcasts | Felt extension / existing Felt library | Seeded |
| Hobbies | Gardening | Gardening | Felt extension / existing Felt library | Seeded |
| Hobbies | Baking | Baking | Felt extension / existing Felt library | Seeded |
| Hobbies | Crafts | Crafts | Felt extension / existing Felt library | Seeded |
| Hobbies | Creative projects | Creative projects | Felt extension / existing Felt library | Seeded |
| Hobbies | Puzzles | Puzzles | Felt extension / existing Felt library | Seeded |
| Hobbies | Board games | Board games | Felt extension / existing Felt library | Seeded |
| Hobbies | Shopping | Shopping | Requested baseline · preset status unconfirmed | Seeded |
| Hobbies | Learning something new | Learning | Felt extension / existing Felt library | Seeded |
| Social | Family | Family | TU Wien screenshot · Figure 3.1 | Seeded |
| Social | Friends | Friends | TU Wien screenshot · Figure 3.1 | Seeded |
| Social | Date | Date | Requested baseline · preset status unconfirmed | Seeded |
| Social | Party | Party | Requested baseline · preset status unconfirmed | Seeded |
| Social | Go out | Go out | Requested baseline · preset status unconfirmed | Seeded |
| Social | Partner | Partner | Felt extension / existing Felt library | Seeded |
| Social | Alone time | Alone time | Felt extension / existing Felt library | Seeded |
| Social | Quality time | Quality time | Felt extension / existing Felt library | Seeded |
| Social | Phone call | Phone call | Felt extension / existing Felt library | Seeded |
| Social | Video call | Video call | Felt extension / existing Felt library | Seeded |
| Social | Messaging | Messaging | Felt extension / existing Felt library | Seeded |
| Social | Social event | Socialising | Felt extension / existing Felt library | Seeded |
| Social | Met someone new | Met someone new | Felt extension / existing Felt library | Seeded |
| Social | Visited someone | Visited someone | Felt extension / existing Felt library | Seeded |
| Social | Had visitors | Had visitors | Felt extension / existing Felt library | Seeded |
| Social | Good conversation | Good conversation | Felt extension / existing Felt library | Seeded |
| Social | Argument | Arguments | Felt extension / existing Felt library | Seeded |
| Social | Social media | Social media | Felt extension / existing Felt library | Seeded |
| Food | Eat healthy | Healthy food | TU Wien screenshot · Figure 3.1 | Seeded |
| Food | Fast food | Fast food | TU Wien screenshot · Figure 3.1 | Seeded |
| Food | Homemade | Homemade | TU Wien screenshot · Figure 3.1 | Seeded |
| Food | Restaurant | Eating out | TU Wien screenshot · Figure 3.1 | Seeded |
| Food | Delivery | Delivery | TU Wien screenshot · Figure 3.1 | Seeded |
| Food | No meat | No meat | Requested baseline · preset status unconfirmed | Seeded |
| Food | No sweets | No sweets | Requested baseline · preset status unconfirmed | Seeded |
| Food | Breakfast | Breakfast | Felt extension / existing Felt library | Seeded |
| Food | Lunch | Lunch | Felt extension / existing Felt library | Seeded |
| Food | Dinner | Dinner | Felt extension / existing Felt library | Seeded |
| Food | Snacks | Snacks | Felt extension / existing Felt library | Seeded |
| Food | Takeaway | Takeaway | Felt extension / existing Felt library | Seeded |
| Food | Cooking | Cooking | Felt extension / existing Felt library | Seeded |
| Food | Meal preparation | Meal preparation | Felt extension / existing Felt library | Seeded |
| Food | Skipped meal | Skipped meal | Felt extension / existing Felt library | Seeded |
| Food | Ate regularly | Ate regularly | Felt extension / existing Felt library | Seeded |
| Food | Ate too much | Ate too much | Felt extension / existing Felt library | Seeded |
| Food | Ate too little | Ate too little | Felt extension / existing Felt library | Seeded |
| Food | Sweet treats | Sweet treats | Felt extension / existing Felt library | Seeded |
| Food | Coffee | Coffee | Felt extension / existing Felt library | Seeded |
| Food | Tea | Tea | Felt extension / existing Felt library | Seeded |
| Food | Energy drink | Energy drinks | Felt extension / existing Felt library | Seeded |
| Food | Alcohol | Alcohol | Felt extension / existing Felt library | Seeded |
| Food | Good meal | Good meal | Historical Daylio app screenshot · NordBo (2018) | Seeded |
| Chores | Cleaning | Cleaning | Historical Daylio app screenshot · NordBo (2018) | Seeded |
| Chores | Laundry | Laundry | Felt extension / existing Felt library | Seeded |
| Chores | Shopping | Shopping | Historical Daylio app screenshot · NordBo (2018) | Seeded |
| Chores | Washing dishes | Washing dishes | Felt extension / existing Felt library | Seeded |
| Chores | Tidying | Tidying | Felt extension / existing Felt library | Seeded |
| Chores | Vacuuming | Vacuuming | Felt extension / existing Felt library | Seeded |
| Chores | Dusting | Dusting | Felt extension / existing Felt library | Seeded |
| Chores | Changing bedding | Changing bedding | Felt extension / existing Felt library | Seeded |
| Chores | Taking out rubbish | Taking out rubbish | Felt extension / existing Felt library | Seeded |
| Chores | Cooking | Cooking | Felt extension / existing Felt library | Seeded |
| Chores | Errands | Errands | Felt extension / existing Felt library | Seeded |
| Chores | Organising | Organising | Felt extension / existing Felt library | Seeded |
| Chores | Decluttering | Decluttering | Felt extension / existing Felt library | Seeded |
| Chores | Home maintenance | Home maintenance | Felt extension / existing Felt library | Seeded |
| Chores | Paying bills | Paying bills | Felt extension / existing Felt library | Seeded |
| Better Me | Meditation | Meditation | Felt extension / existing Felt library | Seeded |
| Better Me | Mindfulness | Mindfulness | Felt extension / existing Felt library | Seeded |
| Better Me | Journaling | Journaling | Felt extension / existing Felt library | Seeded |
| Better Me | Self-care | Self-care | Felt extension / existing Felt library | Seeded |
| Better Me | Therapy | Therapy | Felt extension / existing Felt library | Seeded |
| Better Me | Gratitude | Gratitude | Felt extension / existing Felt library | Seeded |
| Better Me | Positive affirmations | Positive affirmations | Felt extension / existing Felt library | Seeded |
| Better Me | Personal development | Personal development | Felt extension / existing Felt library | Seeded |
| Better Me | Learning | Learning | Felt extension / existing Felt library | Seeded |
| Better Me | Helping others | Helping others | Felt extension / existing Felt library | Seeded |
| Better Me | Kindness | Kindness | Felt extension / existing Felt library | Seeded |
| Better Me | Relaxation | Relaxation | Felt extension / existing Felt library | Seeded |
| Better Me | Time outdoors | Time outdoors | Felt extension / existing Felt library | Seeded |
| Better Me | Took a break | Took a break | Requested baseline · preset status unconfirmed | Seeded |
| Better Me | Practised a skill | Practised a skill | Felt extension / existing Felt library | Seeded |
| Better Me | Set boundaries | Set boundaries | Felt extension / existing Felt library | Seeded |
| Better Me | Asked for help | Asked for help | Felt extension / existing Felt library | Seeded |
| Better Me | Personal achievement | Personal achievement | Felt extension / existing Felt library | Seeded |
| Better Me | Brush teeth | Brush teeth | Requested baseline · preset status unconfirmed | Seeded |
| Better Me | Shower | Shower | Requested baseline · preset status unconfirmed | Seeded |
| Better Me | No social media | No social media | Felt extension / existing Felt library | Seeded |
| Better Me | Reduced screen time | Reduced screen time | Felt extension / existing Felt library | Seeded |
| Productivity | Start early | Start early | Requested baseline · preset status unconfirmed | Seeded |
| Productivity | Make list | Make list | Requested baseline · preset status unconfirmed | Seeded |
| Productivity | Focus | Focus | Requested baseline · preset status unconfirmed | Seeded |
| Productivity | Take a break | Took a break | Requested baseline · preset status unconfirmed | Seeded |
| Productivity | Work | Work | Historical Daylio app screenshot · NordBo (2018) | Seeded |
| Productivity | Study | Studying | Requested baseline · preset status unconfirmed | Seeded |
| Productivity | University | University | Felt extension / existing Felt library | Seeded |
| Productivity | Lectures | Lectures | Felt extension / existing Felt library | Seeded |
| Productivity | Coursework | Coursework | Felt extension / existing Felt library | Seeded |
| Productivity | Programming | Programming | Felt extension / existing Felt library | Seeded |
| Productivity | Meetings | Meetings | Felt extension / existing Felt library | Seeded |
| Productivity | Exams | Exams | Felt extension / existing Felt library | Seeded |
| Productivity | Planning | Planning | Felt extension / existing Felt library | Seeded |
| Productivity | Completed tasks | Completed tasks | Felt extension / existing Felt library | Seeded |
| Productivity | Finished project | Finished project | Felt extension / existing Felt library | Seeded |
| Productivity | Productive | Productive | Felt extension / existing Felt library | Seeded |
| Productivity | Procrastinating | Procrastination | Felt extension / existing Felt library | Seeded |
| Productivity | Distracted | Distracted | Felt extension / existing Felt library | Seeded |
| Productivity | Unproductive | Unproductive | Felt extension / existing Felt library | Seeded |
| Productivity | Missed deadline | Missed deadline | Felt extension / existing Felt library | Seeded |
| Productivity | Reached deadline | Reached deadline | Felt extension / existing Felt library | Seeded |
| Productivity | Deep work | Deep work | Felt extension / existing Felt library | Seeded |
| Romance | Date | Date | Requested baseline · preset status unconfirmed | In Add Group |
| Romance | Date night | Date night | Felt extension / existing Felt library | In Add Group |
| Romance | Quality time | Quality time | Felt extension / existing Felt library | In Add Group |
| Romance | Romantic gesture | Romantic gesture | Felt extension / existing Felt library | In Add Group |
| Romance | Affection | Affection | Felt extension / existing Felt library | In Add Group |
| Romance | Hugging | Hugging | Felt extension / existing Felt library | In Add Group |
| Romance | Kissing | Kissing | Felt extension / existing Felt library | In Add Group |
| Romance | Intimacy | Intimacy | Felt extension / existing Felt library | In Add Group |
| Romance | Shared activity | Shared activity | Felt extension / existing Felt library | In Add Group |
| Romance | Meaningful conversation | Meaningful conversation | Felt extension / existing Felt library | In Add Group |
| Romance | Relationship milestone | Relationship milestone | Felt extension / existing Felt library | In Add Group |
| Romance | Disagreement | Disagreement | Felt extension / existing Felt library | In Add Group |
| Romance | Argument | Arguments | Felt extension / existing Felt library | In Add Group |
| Romance | Reconciliation | Reconciliation | Felt extension / existing Felt library | In Add Group |
| Romance | Time apart | Time apart | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Haircut | Haircut | Requested baseline · preset status unconfirmed | In Add Group |
| Beauty and personal care | Skincare | Skincare | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Makeup | Makeup | Requested baseline · preset status unconfirmed | In Add Group |
| Beauty and personal care | Nails | Nails | Requested baseline · preset status unconfirmed | In Add Group |
| Beauty and personal care | Shower | Shower | Requested baseline · preset status unconfirmed | In Add Group |
| Beauty and personal care | Bath | Bath | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Brush teeth | Brush teeth | Requested baseline · preset status unconfirmed | In Add Group |
| Beauty and personal care | Floss | Floss | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Wash hair | Wash hair | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Shaving | Shaving | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Grooming | Grooming | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Hair styling | Hair styling | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Moisturising | Moisturising | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Personal care | Personal care | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Massage | Massage | Felt extension / existing Felt library | In Add Group |
| Beauty and personal care | Dressed up | Dressed up | Felt extension / existing Felt library | In Add Group |
| Places | Home | Home | Requested baseline · preset status unconfirmed | In Add Group |
| Places | Work | Work | Requested baseline · preset status unconfirmed | In Productivity and the Work suggestion |
| Places | University | University | Felt extension / existing Felt library | In Productivity and the University suggestion |
| Places | Library | Library | Felt extension / existing Felt library | In Add Group |
| Places | Café | Café | Felt extension / existing Felt library | In Add Group |
| Places | Restaurant | Eating out | Felt extension / existing Felt library | In Add Group |
| Places | Gym | Gym | Felt extension / existing Felt library | In Add Group |
| Places | Shops | Shops | Felt extension / existing Felt library | In Add Group |
| Places | Outdoors | Time outdoors | Felt extension / existing Felt library | In Add Group |
| Places | Park | Park | Felt extension / existing Felt library | In Add Group |
| Places | Cinema | Cinema | Felt extension / existing Felt library | In Add Group |
| Places | Friend’s house | Friend’s house | Felt extension / existing Felt library | In Add Group |
| Places | Family home | Family home | Felt extension / existing Felt library | In Add Group |
| Places | Partner’s house | Partner’s house | Felt extension / existing Felt library | In Add Group |
| Places | Travelling | Travelling | Historical Daylio app screenshot · NordBo (2018) | In Travel |
| Places | Holiday | Holiday | Felt extension / existing Felt library | In Travel |
| Places | Public transport | Public transport | Felt extension / existing Felt library | In the Travel suggestion |
| Weather | Sunny | Sunshine | Requested baseline · preset status unconfirmed | In Add Group |
| Weather | Clouds | Clouds | Requested baseline · preset status unconfirmed | In Add Group |
| Weather | Partly cloudy | Partly cloudy | Requested baseline · preset status unconfirmed | In Add Group |
| Weather | Overcast | Overcast | Felt extension / existing Felt library | In Add Group |
| Weather | Rain | Rain | Requested baseline · preset status unconfirmed | In Add Group |
| Weather | Heavy rain | Heavy rain | Felt extension / existing Felt library | In Add Group |
| Weather | Wind | Wind | Requested baseline · preset status unconfirmed | In Add Group |
| Weather | Storm | Storm | Requested baseline · preset status unconfirmed | In Add Group |
| Weather | Thunderstorm | Thunderstorm | Felt extension / existing Felt library | In Add Group |
| Weather | Snow | Snow | Requested baseline · preset status unconfirmed | In Add Group |
| Weather | Fog | Fog | Felt extension / existing Felt library | In Add Group |
| Weather | Frost | Frost | Requested baseline · preset status unconfirmed | In Add Group |
| Weather | Hot | Hot | Felt extension / existing Felt library | In Add Group |
| Weather | Warm | Warm | Felt extension / existing Felt library | In Add Group |
| Weather | Mild | Mild | Felt extension / existing Felt library | In Add Group |
| Weather | Cold | Cold weather | Felt extension / existing Felt library | In Add Group |
| Weather | Freezing | Freezing | Felt extension / existing Felt library | In Add Group |
| Weather | Humid | Humid | Felt extension / existing Felt library | In Add Group |
| Moon | New moon | New moon | Requested baseline · preset status unconfirmed | In Add Group |
| Moon | Waxing crescent | Waxing crescent | Requested baseline · preset status unconfirmed | In Add Group |
| Moon | First quarter | First quarter | Requested baseline · preset status unconfirmed | In Add Group |
| Moon | Waxing gibbous | Waxing gibbous | Requested baseline · preset status unconfirmed | In Add Group |
| Moon | Full moon | Full moon | Requested baseline · preset status unconfirmed | In Add Group |
| Moon | Waning gibbous | Waning gibbous | Requested baseline · preset status unconfirmed | In Add Group |
| Moon | Last quarter | Last quarter | Requested baseline · preset status unconfirmed | In Add Group |
| Moon | Waning crescent | Waning crescent | Requested baseline · preset status unconfirmed | In Add Group |
| Physical symptoms | Headache | Headache | Felt extension / existing Felt library | In Add Group |
| Physical symptoms | Physical pain | Pain | Felt extension / existing Felt library | In Add Group |
| Physical symptoms | Fatigue | Fatigue | Felt extension / existing Felt library | In Add Group |
| Physical symptoms | Nausea | Nausea | Felt extension / existing Felt library | In Add Group |
| Physical symptoms | Cramps | Cramps | Felt extension / existing Felt library | In Add Group |
| Physical symptoms | Fever | Fever | Felt extension / existing Felt library | In Add Group |
| Physical symptoms | Dizziness | Dizziness | Felt extension / existing Felt library | In Add Group |
| Physical symptoms | Congestion | Congestion | Felt extension / existing Felt library | In Add Group |
| Mental wellbeing | Therapy | Therapy | Felt extension / existing Felt library | In Add Group |
| Mental wellbeing | Mindfulness | Mindfulness | Felt extension / existing Felt library | In Add Group |
| Mental wellbeing | Took a break | Took a break | Felt extension / existing Felt library | In Add Group |
| Mental wellbeing | Panic attack | Panic attack | Felt extension / existing Felt library | In Add Group |
| Mental wellbeing | Sensory overload | Sensory overload | Felt extension / existing Felt library | In Add Group |
| Mental wellbeing | Grounding exercise | Grounding exercise | Felt extension / existing Felt library | In Add Group |
| Medication | Took medication | Medication | Felt extension / existing Felt library | In Add Group |
| Medication | Took vitamins | Took vitamins | Felt extension / existing Felt library | In Add Group |
| Medication | Medical appointment | Medical appointment | Felt extension / existing Felt library | In Add Group |
| Medication | Missed medication | Missed medication | Felt extension / existing Felt library | In Add Group |
| Medication | Medication changed | Medication changed | Felt extension / existing Felt library | In Add Group |
| Medication | Picked up prescription | Picked up prescription | Felt extension / existing Felt library | In Add Group |
| Drinks | Drink water | Drank water | Felt extension / existing Felt library | In Add Group |
| Drinks | Coffee | Coffee | Felt extension / existing Felt library | In Add Group |
| Drinks | Tea | Tea | Felt extension / existing Felt library | In Add Group |
| Drinks | Energy drink | Energy drinks | Felt extension / existing Felt library | In Add Group |
| Drinks | Alcohol | Alcohol | Felt extension / existing Felt library | In Add Group |
| Drinks | Soft drink | Soft drink | Felt extension / existing Felt library | In Add Group |
| Drinks | Juice | Juice | Felt extension / existing Felt library | In Add Group |
| University | University | University | Felt extension / existing Felt library | In Add Group |
| University | Lectures | Lectures | Felt extension / existing Felt library | In Add Group |
| University | Coursework | Coursework | Felt extension / existing Felt library | In Add Group |
| University | Study | Studying | Felt extension / existing Felt library | In Add Group |
| University | Exams | Exams | Felt extension / existing Felt library | In Add Group |
| University | Seminar | Seminar | Felt extension / existing Felt library | In Add Group |
| University | Group study | Group study | Felt extension / existing Felt library | In Add Group |
| Work | Work | Work | Felt extension / existing Felt library | In Add Group |
| Work | Meetings | Meetings | Felt extension / existing Felt library | In Add Group |
| Work | Deep work | Deep work | Felt extension / existing Felt library | In Add Group |
| Work | Worked from home | Worked from home | Felt extension / existing Felt library | In Add Group |
| Work | Commute | Commute | Felt extension / existing Felt library | In Add Group |
| Work | Overtime | Overtime | Felt extension / existing Felt library | In Add Group |
| Work | Day off | Day off | Felt extension / existing Felt library | In Add Group |
| Relationships | Friends | Friends | Felt extension / existing Felt library | In Add Group |
| Relationships | Family | Family | Felt extension / existing Felt library | In Add Group |
| Relationships | Partner | Partner | Felt extension / existing Felt library | In Add Group |
| Relationships | Good conversation | Good conversation | Felt extension / existing Felt library | In Add Group |
| Relationships | Set boundaries | Set boundaries | Felt extension / existing Felt library | In Add Group |
| Relationships | Reconciliation | Reconciliation | Felt extension / existing Felt library | In Add Group |
| Pets | Walked pet | Walked pet | Felt extension / existing Felt library | In Add Group |
| Pets | Fed pet | Fed pet | Felt extension / existing Felt library | In Add Group |
| Pets | Played with pet | Played with pet | Felt extension / existing Felt library | In Add Group |
| Pets | Veterinary visit | Veterinary visit | Felt extension / existing Felt library | In Add Group |
| Pets | Pet grooming | Pet grooming | Felt extension / existing Felt library | In Add Group |
| Travel | Travelling | Travelling | Felt extension / existing Felt library | In Add Group |
| Travel | Holiday | Holiday | Felt extension / existing Felt library | In Add Group |
| Travel | Public transport | Public transport | Felt extension / existing Felt library | In Add Group |
| Travel | Flight | Flight | Felt extension / existing Felt library | In Add Group |
| Travel | Road trip | Road trip | Felt extension / existing Felt library | In Add Group |
| Travel | Sightseeing | Sightseeing | Felt extension / existing Felt library | In Add Group |
| Finances | Paying bills | Paying bills | Felt extension / existing Felt library | In Add Group |
| Finances | Budgeting | Budgeting | Felt extension / existing Felt library | In Add Group |
| Finances | Saved money | Saved money | Felt extension / existing Felt library | In Add Group |
| Finances | Unplanned purchase | Unplanned purchase | Felt extension / existing Felt library | In Add Group |
| Finances | No-spend day | No-spend day | Felt extension / existing Felt library | In Add Group |
| Bad habits | Procrastinating | Procrastination | Felt extension / existing Felt library | In Add Group |
| Bad habits | Skipped meal | Skipped meal | Felt extension / existing Felt library | In Add Group |
| Bad habits | Doomscrolling | Doomscrolling | Felt extension / existing Felt library | In Add Group |
| Bad habits | Nail biting | Nail biting | Felt extension / existing Felt library | In Add Group |
| Bad habits | Stayed up scrolling | Stayed up scrolling | Felt extension / existing Felt library | In Add Group |
| Screen time | Social media | Social media | Felt extension / existing Felt library | In Add Group |
| Screen time | No social media | No social media | Felt extension / existing Felt library | In Add Group |
| Screen time | Reduced screen time | Reduced screen time | Felt extension / existing Felt library | In Add Group |
| Screen time | Television | Television | Felt extension / existing Felt library | In Add Group |
| Screen time | Device-free time | Device-free time | Felt extension / existing Felt library | In Add Group |
| Screen time | Screen break | Screen break | Felt extension / existing Felt library | In Add Group |
| Personal routines | Brush teeth | Brush teeth | Felt extension / existing Felt library | In Add Group |
| Personal routines | Shower | Shower | Felt extension / existing Felt library | In Add Group |
| Personal routines | Skincare | Skincare | Felt extension / existing Felt library | In Add Group |
| Personal routines | Drink water | Drank water | Felt extension / existing Felt library | In Add Group |
| Personal routines | Morning routine | Morning routine | Felt extension / existing Felt library | In Add Group |
| Personal routines | Evening routine | Evening routine | Felt extension / existing Felt library | In Add Group |
| Significant events | Birthday | Birthday | ScreensDesign public screen description | In Add Group |
| Significant events | Anniversary | Anniversary | Felt extension / existing Felt library | In Add Group |
| Significant events | Celebration | Celebration | Felt extension / existing Felt library | In Add Group |
| Significant events | Relationship milestone | Relationship milestone | Felt extension / existing Felt library | In Add Group |
| Significant events | Graduation | Graduation | Felt extension / existing Felt library | In Add Group |
| Significant events | Moved home | Moved home | Felt extension / existing Felt library | In Add Group |
| Significant events | Personal achievement | Personal achievement | Felt extension / existing Felt library | In Add Group |
| Emotions | Happy | Happy | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Excited | Excited | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Grateful | Grateful | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Relaxed | Relaxed | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Content | Content | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Tired | Tired | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Unsure | Uncertain | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Bored | Bored | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Anxious | Anxious | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Angry | Angry | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Stressed | Stressed | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Sad | Sad | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Desperate | Desperate | Requested emotion list · dedicated Daylio inventory unconfirmed | Seeded |
| Emotions | Hopeful | Hopeful | Felt extension / existing Felt library | Seeded |
| Emotions | Proud | Proud | Felt extension / existing Felt library | Seeded |
| Emotions | Joyful | Joyful | Felt extension / existing Felt library | Seeded |
| Emotions | Amused | Amused | Felt extension / existing Felt library | Seeded |
| Emotions | Playful | Playful | Felt extension / existing Felt library | Seeded |
| Emotions | Loved | Loved | Felt extension / existing Felt library | Seeded |
| Emotions | Affectionate | Affectionate | Felt extension / existing Felt library | Seeded |
| Emotions | Comforted | Comforted | Felt extension / existing Felt library | Seeded |
| Emotions | Safe | Safe | Felt extension / existing Felt library | Seeded |
| Emotions | Peaceful | Peaceful | Felt extension / existing Felt library | Seeded |
| Emotions | Calm | Calm | Felt extension / existing Felt library | Seeded |
| Emotions | Relieved | Relieved | Felt extension / existing Felt library | Seeded |
| Emotions | Motivated | Motivated | Felt extension / existing Felt library | Seeded |
| Emotions | Focused | Focused | Felt extension / existing Felt library | Seeded |
| Emotions | Energetic | Energetic | Felt extension / existing Felt library | Seeded |
| Emotions | Inspired | Inspired | Felt extension / existing Felt library | Seeded |
| Emotions | Determined | Determined | Felt extension / existing Felt library | Seeded |
| Emotions | Curious | Curious | Felt extension / existing Felt library | Seeded |
| Emotions | Confident | Confident | Felt extension / existing Felt library | Seeded |
| Emotions | Overwhelmed | Overwhelmed | Felt extension / existing Felt library | Seeded |
| Emotions | Worried | Worried | Felt extension / existing Felt library | Seeded |
| Emotions | Restless | Restless | Felt extension / existing Felt library | Seeded |
| Emotions | Nervous | Nervous | Felt extension / existing Felt library | Seeded |
| Emotions | Afraid | Afraid | Felt extension / existing Felt library | Seeded |
| Emotions | Insecure | Insecure | Felt extension / existing Felt library | Seeded |
| Emotions | Lonely | Lonely | Felt extension / existing Felt library | Seeded |
| Emotions | Numb | Numb | Felt extension / existing Felt library | Seeded |
| Emotions | Disappointed | Disappointed | Felt extension / existing Felt library | Seeded |
| Emotions | Empty | Empty | Felt extension / existing Felt library | Seeded |
| Emotions | Hopeless | Hopeless | Felt extension / existing Felt library | Seeded |
| Emotions | Disconnected | Disconnected | Felt extension / existing Felt library | Seeded |
| Emotions | Vulnerable | Vulnerable | Felt extension / existing Felt library | Seeded |
| Emotions | Miserable | Miserable | Felt extension / existing Felt library | Seeded |
| Emotions | Frustrated | Frustrated | Felt extension / existing Felt library | Seeded |
| Emotions | Irritable | Irritable | Felt extension / existing Felt library | Seeded |
| Emotions | Annoyed | Annoyed | Felt extension / existing Felt library | Seeded |
| Emotions | Resentful | Resentful | Felt extension / existing Felt library | Seeded |
| Emotions | Bitter | Bitter | Felt extension / existing Felt library | Seeded |
| Emotions | Impatient | Impatient | Felt extension / existing Felt library | Seeded |
| Emotions | Exhausted | Exhausted | Felt extension / existing Felt library | Seeded |
| Emotions | Drained | Drained | Felt extension / existing Felt library | Seeded |
| Emotions | Sleepy | Sleepy | Felt extension / existing Felt library | Seeded |
| Emotions | Unmotivated | Unmotivated | Felt extension / existing Felt library | Seeded |
| Emotions | Sluggish | Sluggish | Felt extension / existing Felt library | Seeded |
| Emotions | Confused | Confused | Felt extension / existing Felt library | Seeded |
| Emotions | Guilty | Guilty | Felt extension / existing Felt library | Seeded |
| Emotions | Embarrassed | Embarrassed | Felt extension / existing Felt library | Seeded |
| Emotions | Ashamed | Ashamed | Felt extension / existing Felt library | Seeded |
| Emotions | Nostalgic | Nostalgic | Felt extension / existing Felt library | Seeded |
| Emotions | Jealous | Jealous | Felt extension / existing Felt library | Seeded |
| Emotions | Indifferent | Indifferent | Felt extension / existing Felt library | Seeded |
| Emotions | Surprised | Surprised | Felt extension / existing Felt library | Seeded |
| Emotions | Conflicted | Conflicted | Felt extension / existing Felt library | Seeded |
| Measurements | Sleep quality | Sleep quality | Daylio App Store release notes · verified scale concept | Seeded |
| Measurements | Energy | Energy | Daylio App Store release notes · verified scale concept | Seeded |
| Measurements | Stress | Stress | Daylio App Store release notes · verified scale concept | Seeded |
| Measurements | Pain | Physical pain | Daylio App Store release notes · verified scale concept | Seeded |
| Measurements | Anxiety | Anxiety | Felt extension / existing Felt library | Seeded |
| Measurements | Motivation | Motivation | Felt extension / existing Felt library | Seeded |
| Measurements | Focus | Focus | Felt extension / existing Felt library | Seeded |
| Measurements | Productivity | Productivity | Felt extension / existing Felt library | Seeded |
| Measurements | Fatigue | Fatigue | Felt extension / existing Felt library | Seeded |
| Measurements | Appetite | Appetite | Felt extension / existing Felt library | Seeded |
| Measurements | Confidence | Confidence | Felt extension / existing Felt library | Seeded |
| Measurements | Social energy | Social energy | Felt extension / existing Felt library | Seeded |
| Measurements | Irritability | Irritability | Felt extension / existing Felt library | Seeded |
| Measurements | Overall wellbeing | Overall wellbeing | Felt extension / existing Felt library | Seeded |
| Measurements | Sleep duration | Sleep duration | Public user scale example · starter status unconfirmed | Seeded |
| Measurements | Study duration | Study duration | Felt extension / existing Felt library | Seeded |
| Measurements | Exercise duration | Exercise duration | Felt extension / existing Felt library | Seeded |
| Measurements | Screen time | Screen time | Felt extension / existing Felt library | Seeded |
| Measurements | Steps | Steps | ScreensDesign Health permission description · scale preset unconfirmed | Seeded |
| Measurements | Caffeine | Caffeine | Public user scale example · starter status unconfirmed | Seeded |
| Measurements | Flow focus | Flow focus | Public user scale example · starter status unconfirmed | Seeded |

## Open verification

- Enumerate every current Add Group, Add Scale, archived starter, challenge, Important Day and template in a fresh Daylio install with Premium access. Check iOS and Android separately. The historical and public views leave gaps in exact wording, availability, and suggested versus user-created items.
- Confirm which public scale examples are built-in and compare their ranges, label sets and units. Felt currently treats these as editable numeric presets.
- The Felt store currently uses local SwiftData. The catalogue derives stable identifiers and avoids reinsertion on repeated local imports. Live iCloud provisioning, replica reconciliation and multi-device migration remain open.

## Felt catalogue revision 2

Romance gained Cuddling, Felt loved, Felt appreciated and Missed partner. Sexual wellbeing adds Sex, Masturbation, Orgasm, four libido options, satisfaction, dissatisfaction, frustration, discomfort, contraception, and a sexual health appointment. Six private measurements accompany those groups. These additions come from the Felt feature brief. Apple Health Sexual Activity is a separate opt-in integration. [Private tracking](PRIVATE_TRACKING.md)
