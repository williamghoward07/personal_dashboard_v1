# Study Copilot on iPhone: UX audit

Written before any screen was built. Two audits were made separately (Claude's, and an independent read-only one by GPT Astra) and the differences settled below. Section 7 records the second pass, on the real screens.

## 1. What the web app gets wrong for a phone

| Problem (inventory, "Honest status") | Why it hurts on the move | Answer |
| --- | --- | --- |
| Capture is slow: open, find the module, open the form, fill it, save | A thought between lectures has about five seconds | One button on every tab opens a sheet with the keyboard up. Type, Save. Also a widget, Siri and the share sheet |
| No offline | Lecture theatres and trains | Everything already loaded can be read; edits are queued and marked as waiting |
| The query bar guesses between Find, Ask and Capture | You can't tell what a press will do | Search finds. "Ask AI" is a separate, labelled button. Capture is its own place. There is no Auto mode |
| Home is a grid of eight equal cards | On a phone that is eight screens of scrolling before "what now?" | Today is one ordered list; the grid is not copied |
| "Tasks" in the menu means Habits, and there are also todos, education tasks and coursework tasks | Four things share a name | Habits are called Habits. Todos and Habits are in one tab |
| Two half-lights show prep and follow-up by colour alone | Unreadable at a glance, and by VoiceOver | The words are shown: "Prep not handed in", "Follow-up to do" |
| The Daily Goals ring doesn't count coursework | One percentage suggests it covers everything | Counts are shown by source, with no combined score |

## 2. What Will does on the move, in order

1. Walks to a lecture: where is it, when, is prep done, what do I open?
2. Has a thought or is told something: keep it.
3. Has ten minutes: what is worth doing now?
4. Gets up: morning steps.
5. Sits down to work: open the workspace, start the timer.
6. Leaves a session: hand in, note what to follow up.
7. Meets someone: who are they, what was I going to bring up?
8. Checks money.
9. Evening: what is tomorrow?

## 3. Structure

Five tabs, with a Capture button floating above all of them and Search at the top of each.

| Tab | Its one job | Holds |
| --- | --- | --- |
| **Today** | What now? | Next session, due today, morning steps and habits, running timer, follow-ups, then tomorrow |
| **Calendar** | When? | Agenda by day with a week strip; events, sessions, deadlines, routines; add an event, block time, schedule a routine |
| **Study** | What work is there? | Work list, timetable, tests, announcements, workspaces, coursework |
| **Lists** | What have I promised to do? | Todos, Inbox, Habits |
| **More** | Everything else | People, Money, Bible, Research, Apps, AI usage, Settings |

Every feature is one tap (a tab) or two (a tab and a row) from anywhere.

## 4. Feature by feature

**Keep** = same job, native controls. **Reshape** = same data, different shape. **Merge** = lives inside another screen. **Web only** = left out, with the reason.

| Web feature | Verdict | On the phone |
| --- | --- | --- |
| Home grid, drag and resize | Reshape | Today's fixed order answers "what now?"; arranging cards is desk work |
| Query bar: Find | Reshape | Search. Results from the phone's own copy appear as you type, so it works offline |
| Query bar: Ask | Reshape | An "Ask AI" button under the search field. It needs the site and says so |
| Query bar: Act, Brain Dump | Merge | Capture → "Sort with AI". Each draft is confirmed before anything is written |
| Daily Goals | Merge | Today's due list and habits |
| Due soon | Merge | Today and Study |
| Quick timer, focus timer | Reshape | A timer row on Today and in each workspace: start, pause, stop, "I stopped at…", discard. Needs a connection, because the server keeps the time |
| Lectures work list | Keep | Study's first screen: Upcoming, Past due, Done, with a module filter. Suggested dates get Confirm / Change / Dismiss |
| Timetable, Next 7 days | Keep | Study → Sessions, and Calendar |
| Session view (prep, readings, notes, follow-up) | Reshape | One screen ordered by when you need it: where and when, readings to open, tasks, note, Mark as done. Follow-up appears after hand-in |
| "Open next" (launch set) | Reshape | iOS can't open five tabs at once, so one button opens the next unread source and offers to tick it when you return |
| From Blackboard | Keep | Inside the session: open, Pin as a reading, Not relevant |
| Tests | Merge | Study → Tests |
| Announcements | Keep | Study → Announcements |
| Blackboard sync and its AI pass | Web only | The browser extension does this through the signed-in browser. The app shows when it last synced |
| Workspaces, folders, sources, readings, thinking log, todos, time | Reshape | List with folders and search. Inside: Sources first, then Todos, Log, Time |
| Workspace drag layout, full screen, section hiding | Web only | Desk arrangement. Sections hidden on the web still show here if they have something in them |
| Workspace Markdown export | Keep | Share sheet |
| Education modules and coursework `tasks` | Reshape | Study → Coursework: by module, at-risk first, status, time |
| Captured study tasks (`education_tasks`) | Merge | Today and Coursework, labelled "Captured". The two tables stay separate |
| OneNote pages | Keep | A module's list of pages; opens in OneNote |
| Connecting OneNote, To Do, Google, Starling | Web only | Connections belong to the website's own sign-ins. Settings shows their state and opens the page |
| Notes document → todos | Web only | Its table isn't on the live database |
| Todos: lists, subtasks, stars, due dates and times, completed | Keep | Lists → Todos. Swipe to finish, star or delete |
| Microsoft To Do sync | Keep | Sent with every change. If To Do refuses a change, nothing is pulled until it succeeds, so a tick isn't undone |
| Habits, weekly targets, steps, morning routine, heatmap | Keep | Lists → Habits; steps are also on Today |
| Calendar month / week / day / year | Reshape | Week strip and agenda, with a month picker. Hour grids don't fit a phone |
| Routines, drag to schedule | Reshape | Choose a routine and a time |
| Time-block wizard | Reshape | Pick tasks and a window, see the plan, confirm |
| People, conversations, follow-ups, places | Keep | People. Follow-ups due also show on Today |
| Natural-language quick add for people | Merge | "Fill in from a note" on the add-person form, which still has to be saved |
| Google Contacts sync | Keep | A menu item on People; needs the site |
| Instagram follows | Merge | People → Follows, with import from the Files app |
| Money: balances, Spaces, transactions, breakdown | Keep | Balances with their age, search, this month's spending |
| Starling sync | Keep | Pull to refresh; needs the site |
| PDF statement import | Web only | A one-off desk job with a long table to review |
| Bible: active study, sessions, questions, passages, topics | Keep | Opens on the current session. References only; tapping one opens a Bible site |
| Bible study import from an AI reply | Keep | Copy the prompt, paste the reply, check it, import |
| Research prompts, Perplexity links | Keep | Copy with one tap, search, save |
| gstack command bank | Web only | A reference for commands typed at a computer |
| App Library, launcher | Reshape | Searchable grid by folder. Sorting and folder colours stay on the web |
| AI usage | Keep | More → AI usage |
| Settings: hidden tabs, theme | Reshape | Follows the phone's light or dark setting. Hidden web tabs don't affect the phone |
| Alexa reminders | Web only | Works through the speaker and has no screen |
| Health | Left out | Hidden on the web too |

## 5. Beyond the app itself

| Extra | Verdict | Reason |
| --- | --- | --- |
| Share sheet | Build | Most sources are found in Safari. Saves to the app's inbox even offline, and never sees the sign-in |
| Today widget (home and lock screen) | Build | Answers "where next?" without opening the app |
| Quick-capture App Intent | Build | Siri, Shortcuts, the Action button |
| Timer Live Activity | Later | Only worth it once the timer is in regular use |
| Push notifications | Not built | None exist on the web, and adding them would need server work |

## 6. Where the two audits differed

- **Capture's default.** Astra wanted "Save to Inbox" beside "Add todo". Settled: Save makes a todo, which is what a captured line nearly always is, and "Keep in Inbox" is the second choice.
- **Follow-ups under Lists.** Settled: they belong to People, and show on Today when open. In two places in the menu they would look like two lists.
- **Research under Study.** Settled: More. It is a prompt library, not coursework.
- **Agreed by both:** the five tabs, no Auto mode, prep and follow-up in words, freshness shown, no combined percentage, no PDF import, and never showing a feed that failed to load as an empty day.

Rules for every screen: 44-point targets; Dynamic Type to the largest size; colour never the only signal; a VoiceOver label on every control; undo for anything a slip could finish or delete; loading, empty, offline and error states that say what to do next.

## 7. Second pass, on the real screens

Done on 25 Dec 2026 in Demo mode, on an iPhone 17e and an iPhone 18 Pro Max. All the main screens and most detail screens were looked at in light mode on the 17e. Dark mode at large accessibility text was checked on nine screens. The main sheets and forms and the welcome screen were drawn in light mode on the 18 Pro Max, and the welcome screen and coursework form in dark mode too. The small one- and two-field sheets were not looked at one by one. A last sweep opened 38 screens on the 18 Pro Max in dark mode at large accessibility text and found nothing that needed fixing. Not every screen was checked in every combination of phone, colour mode and text size.

Left as they are: forms use the system's grey or black background instead of the page colour, and at large accessibility text a long empty-state title can be cut short by the system view.

| Found | Fixed |
|---|---|
| "Sign in with Google" was dark text on a dark button, so it couldn't be read | White text, checked in light and dark |
| Numbers in the coursework, habit and workspace forms had no label once filled in | Each number has its label beside it |
| Capture and each screen's own Add were both a "+" | Capture is now a pencil; "+" always means "add to this screen" |
| Buttons and links were the colour of plain text, so "Start timer" or "Delete" didn't look tappable | Actions are green and deletes red |
| Two status tags on one line could clip the second ("Follow-up to do") | Tags wrap and are never cut off |
| At the largest text sizes tags overlapped in the calendar, and ticks and Capture outgrew their circles | The icon gives way to the words, and controls keep their size |
| Today said "Nothing is due" before anything had loaded | It says it's loading |
| "Sort" took a note out of the inbox before it was saved anywhere | The note stays until it's filed |
| The Sync screen could say "Everything is up to date" when a sync had failed | It names the problem |
| The habit grid showed "done" and "partly done" by shade alone | Different marks, and VoiceOver reads this week day by day |
| Module workspaces repeated the module code and didn't show their sessions | One code, with the next two sessions at the top |

Left as they are: in dark mode the cards are darker than the page, which is the system's own grouped-list look rather than DESIGN.md's lighter card.
