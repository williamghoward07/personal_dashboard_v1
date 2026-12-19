// gstack command bank: a fixed reference list of every gstack slash command,
// explained in plain English. Static on purpose: it is a snapshot of one
// upstream commit, not user data, so there is no table behind it.
//
// Source: https://github.com/garrytan/gstack at GSTACK_SOURCE.commit. Every
// top-level folder with a SKILL.md (plus `claude-code`, which ships only a
// SKILL.md.tmpl, and the root SKILL.md router `/gstack`). Packs come from
// `packs/skill-packs.json`. To refresh: re-clone, diff the folder list against
// GSTACK_COMMANDS, and bump GSTACK_SOURCE.

export const GSTACK_SOURCE = {
  repo: 'https://github.com/garrytan/gstack',
  commit: 'ae125f2',
  reviewedOn: '19 Dec 2026',
} as const

export type GstackPackId =
  | 'core'
  | 'design'
  | 'ios'
  | 'browser'
  | 'release'
  | 'ops'
  | 'dev-tools'
  | 'gbrain'
  | 'none'

export const GSTACK_PACKS: readonly { id: GstackPackId; label: string; blurb: string }[] = [
  { id: 'core', label: 'Core', blurb: 'The default set: planning, code review, testing, shipping and safety guards.' },
  { id: 'design', label: 'Design', blurb: 'Design systems, mockups, HTML and animation, and design reviews.' },
  { id: 'ios', label: 'iOS', blurb: 'Testing, fixing and design-checking iPhone and iPad apps.' },
  { id: 'browser', label: 'Browser', blurb: 'Letting the agent drive a real browser, scrape pages and share it.' },
  { id: 'release', label: 'Release', blurb: 'Merging, deploying, watching production and release docs.' },
  { id: 'ops', label: 'Ops', blurb: 'Retros, benchmarks, saving context and running many agents at once.' },
  { id: 'dev-tools', label: 'Dev tools', blurb: 'Second opinions, specs, diagrams, PDFs, test audits and skill writing.' },
  { id: 'gbrain', label: 'GBrain', blurb: "Setup for gstack's optional memory database, GBrain." },
  { id: 'none', label: 'Not in a pack', blurb: 'Skills that ship with gstack but sit outside every pack.' },
]

/**
 * One badge per command. When two apply, the first in this order wins and
 * the other fact goes in `note`: installed > setup > overlaps > not-tried.
 */
export type GstackStatus = 'installed' | 'overlaps' | 'setup' | 'not-tried'

export const GSTACK_STATUS_LABEL: Record<GstackStatus, string> = {
  installed: 'Installed (lean)',
  overlaps: 'Overlaps',
  setup: 'Mac only / setup',
  'not-tried': 'Not tried',
}

export type GstackCommand = {
  /** Slash command without the slash, e.g. `office-hours`. */
  name: string
  pack: GstackPackId
  what: string
  when: string
  status: GstackStatus
  /** Why the badge applies, or a second fact the badge can't show. */
  note?: string
}

const BROWSER_SETUP = 'Needs Bun and Chromium. Also overlaps with T3’s preview browser.'
const IOS_SETUP = 'Mac only. Adds a debug package to the app.'
const HOOK_SETUP = 'A hook that needs bash.'

export const GSTACK_COMMANDS: readonly GstackCommand[] = [
  // ── Core ──────────────────────────────────────────────────────────────
  {
    name: 'office-hours',
    pack: 'core',
    what: 'A YC-style coaching chat that asks hard questions about an idea, one at a time, and ends with a short design doc.',
    when: 'Before building a new dashboard feature, to check it is worth building at all.',
    status: 'installed',
  },
  {
    name: 'autoplan',
    pack: 'core',
    what: 'Runs a plan through the CEO, design, engineering and developer-experience reviews in one go, before any code is written.',
    when: 'You have a written feature plan and want every review done without calling each one.',
    status: 'not-tried',
  },
  {
    name: 'plan-ceo-review',
    pack: 'core',
    what: 'Reviews a plan like a founder would: is the idea big enough, and is the scope right?',
    when: 'A plan feels timid and you want someone to push you to think bigger.',
    status: 'not-tried',
  },
  {
    name: 'plan-eng-review',
    pack: 'core',
    what: 'Reviews a plan like an engineering manager: architecture, data flow, edge cases and tests, settled one decision at a time.',
    when: 'After office hours, before writing the code for a feature.',
    status: 'installed',
  },
  {
    name: 'review',
    pack: 'core',
    what: 'Reads your code changes before they are merged and points out bugs and problems.',
    when: 'Your branch is done and you want a second pair of eyes before the PR.',
    status: 'overlaps',
    note: 'Overlaps with /code-review.',
  },
  {
    name: 'qa',
    pack: 'core',
    what: 'Tests the running site, API or background jobs like a tester would, then fixes the bugs it finds.',
    when: 'A feature works in tests but you want it clicked through for real.',
    status: 'overlaps',
    note: 'Overlaps with T3’s preview browser.',
  },
  {
    name: 'ship',
    pack: 'core',
    what: 'Merges the main branch in, runs the tests, reviews the diff, bumps the version and changelog, then pushes and opens a PR.',
    when: 'A feature is finished and you want it packaged into a PR in one step.',
    status: 'overlaps',
    note: 'Overlaps with the repo hooks and the PR flow.',
  },
  {
    name: 'careful',
    pack: 'core',
    what: 'Warns before the agent runs a command that deletes or overwrites things.',
    when: 'You are working near data you can’t get back, like a database or a big folder.',
    status: 'setup',
    note: HOOK_SETUP,
  },
  {
    name: 'freeze',
    pack: 'core',
    what: 'Stops the agent editing files outside one folder for the rest of the session.',
    when: 'You want a change kept strictly inside one part of the codebase.',
    status: 'setup',
    note: HOOK_SETUP,
  },
  {
    name: 'unfreeze',
    pack: 'core',
    what: 'Removes the folder limit set by /freeze, so the agent can edit anywhere again.',
    when: 'The focused change is done and the next task touches other folders.',
    status: 'setup',
    note: 'Goes with /freeze, which is a bash hook.',
  },

  // ── Design ────────────────────────────────────────────────────────────
  {
    name: 'design-consultation',
    pack: 'design',
    what: 'Researches your area, proposes a full design system (fonts, colours, spacing) and shows previews.',
    when: 'Starting a new app that has no look yet.',
    status: 'not-tried',
  },
  {
    name: 'design-html',
    pack: 'design',
    what: 'Turns an approved mockup into production-quality HTML and CSS where text wraps and resizes properly.',
    when: 'You have a mockup you like and want it built as a real page.',
    status: 'not-tried',
  },
  {
    name: 'design-motion',
    pack: 'design',
    what: 'Adds animation to a UI component in code, or exports an approved design as a looping video or GIF.',
    when: 'A card or menu should animate in, or you want a GIF to show off a design.',
    status: 'not-tried',
  },
  {
    name: 'design-review',
    pack: 'design',
    what: 'Looks at a live screen with a designer’s eye and fixes spacing and visual problems.',
    when: 'A page works but looks a bit off.',
    status: 'not-tried',
  },
  {
    name: 'design-shotgun',
    pack: 'design',
    what: 'Generates several design options side by side, takes your feedback and iterates.',
    when: 'You don’t know what a new page should look like and want options to pick from.',
    status: 'not-tried',
  },
  {
    name: 'design-taste',
    pack: 'design',
    what: 'Measures a website or screenshot you like and records its fonts, colours and spacing as design tokens.',
    when: 'You want your app to borrow the feel of a site you admire.',
    status: 'not-tried',
  },
  {
    name: 'plan-design-review',
    pack: 'design',
    what: 'A senior designer reviews a plan before any UI is built, scores it and fills in the missing design decisions.',
    when: 'A feature plan has a UI part and you want the design settled first.',
    status: 'installed',
  },

  // ── iOS ───────────────────────────────────────────────────────────────
  {
    name: 'ios-qa',
    pack: 'ios',
    what: 'Tests a SwiftUI app on a real iPhone or iPad and reports what breaks.',
    when: 'You are building an iPhone app and want it tested on the device.',
    status: 'setup',
    note: IOS_SETUP,
  },
  {
    name: 'ios-fix',
    pack: 'ios',
    what: 'Finds and fixes a bug in an iOS app on its own.',
    when: 'An iPhone app has a known bug you want patched.',
    status: 'setup',
    note: IOS_SETUP,
  },
  {
    name: 'ios-design-review',
    pack: 'ios',
    what: 'Checks an iOS app’s visuals on a real device against Apple’s design guidelines.',
    when: 'An iPhone app works but you want it to look and feel native.',
    status: 'setup',
    note: IOS_SETUP,
  },
  {
    name: 'ios-sync',
    pack: 'ios',
    what: 'Rebuilds the debug package the other iOS skills use, after gstack updates.',
    when: 'The iOS skills stop working after a gstack upgrade.',
    status: 'setup',
    note: IOS_SETUP,
  },
  {
    name: 'ios-clean',
    pack: 'ios',
    what: 'Removes the debug package and its wiring from an iOS app.',
    when: 'Before releasing an iPhone app that was tested with the iOS skills.',
    status: 'setup',
    note: IOS_SETUP,
  },

  // ── Browser ───────────────────────────────────────────────────────────
  {
    name: 'browse',
    pack: 'browser',
    what: 'Lets the agent drive a real browser: open pages, click through flows, take screenshots and read console errors.',
    when: 'You want the agent to check a page in a browser itself.',
    status: 'setup',
    note: BROWSER_SETUP,
  },
  {
    name: 'open-gstack-browser',
    pack: 'browser',
    what: 'Opens gstack’s own Chromium browser with its AI sidebar built in.',
    when: 'You want to watch the agent browse in a window you can see.',
    status: 'setup',
    note: BROWSER_SETUP,
  },
  {
    name: 'pair-agent',
    pack: 'browser',
    what: 'Shares your browser with another AI agent (Codex, Cursor and so on) so it can browse through it.',
    when: 'A second agent needs to use the same signed-in browser as Claude.',
    status: 'setup',
    note: BROWSER_SETUP,
  },
  {
    name: 'scrape',
    pack: 'browser',
    what: 'Pulls data off a web page using your real, signed-in browser.',
    when: 'You need a table from a site that needs you logged in.',
    status: 'setup',
    note: BROWSER_SETUP,
  },
  {
    name: 'setup-browser-cookies',
    pack: 'browser',
    what: 'Copies the logins (cookies) from your normal browser into the agent’s browser.',
    when: 'The agent needs to test a page that sits behind a login.',
    status: 'setup',
    note: BROWSER_SETUP,
  },
  {
    name: 'skillify',
    pack: 'browser',
    what: 'Saves your last successful /scrape as a reusable skill, so the same scrape runs again without working it out.',
    when: 'You will scrape the same page every week.',
    status: 'setup',
    note: BROWSER_SETUP,
  },

  // ── Release ───────────────────────────────────────────────────────────
  {
    name: 'build-check',
    pack: 'release',
    what: 'Runs the project’s checks and tests and keeps fixing until everything passes.',
    when: 'The tests are red and you just want them green.',
    status: 'not-tried',
  },
  {
    name: 'canary',
    pack: 'release',
    what: 'Watches the live site after a deploy, with screenshots and console checks, to catch anything that broke.',
    when: 'Right after a deploy, to confirm production really works.',
    status: 'not-tried',
  },
  {
    name: 'document-release',
    pack: 'release',
    what: 'Checks the docs after a change and updates anything now out of date.',
    when: 'A feature has shipped and the README or docs should mention it.',
    status: 'not-tried',
  },
  {
    name: 'gstack-upgrade',
    pack: 'release',
    what: 'Updates gstack itself to the latest version.',
    when: 'A new gstack release is out.',
    status: 'not-tried',
  },
  {
    name: 'land-and-deploy',
    pack: 'release',
    what: 'Merges a PR and deploys it to production in one go.',
    when: 'A PR is approved and should go live now.',
    status: 'not-tried',
  },
  {
    name: 'landing-report',
    pack: 'release',
    what: 'A read-only view of which version numbers open branches have claimed, and which one your next /ship would take.',
    when: 'Several workspaces are shipping at once and you want to avoid version clashes.',
    status: 'not-tried',
  },
  {
    name: 'merge-queue',
    pack: 'release',
    what: 'Ranks open pull requests by which can merge now and who can unblock the rest. Read-only.',
    when: 'Lots of PRs are open and you want to know what to merge first.',
    status: 'not-tried',
  },
  {
    name: 'modernize',
    pack: 'release',
    what: 'Brings an old PR up to date with the main branch, then recommends updating it, reworking it or closing it.',
    when: 'A PR has sat for weeks and main has moved on.',
    status: 'not-tried',
  },
  {
    name: 'setup-deploy',
    pack: 'release',
    what: 'Configures how /land-and-deploy deploys your project.',
    when: 'Once, before using /land-and-deploy for the first time.',
    status: 'not-tried',
  },

  // ── Ops ───────────────────────────────────────────────────────────────
  {
    name: 'benchmark',
    pack: 'ops',
    what: 'Measures how fast your web pages load and flags any that got slower.',
    when: 'The dashboard feels sluggish after a change.',
    status: 'not-tried',
  },
  {
    name: 'benchmark-models',
    pack: 'ops',
    what: 'Runs the same task through different AI models (Claude, GPT, Gemini) and compares the results.',
    when: 'You want to know which model does a job best before relying on it.',
    status: 'not-tried',
  },
  {
    name: 'captain',
    pack: 'ops',
    what: 'One lead agent coordinates many worker agents, each on its own branch, and merges their work in batches. Also called /crew.',
    when: 'You run lots of agents in parallel and need one of them in charge of merging.',
    status: 'not-tried',
  },
  {
    name: 'ci-audit',
    pack: 'ops',
    what: 'Audits your GitHub Actions: what is slow, what costs money and what could be cached.',
    when: 'CI takes too long on every PR.',
    status: 'not-tried',
  },
  {
    name: 'complexity-killer',
    pack: 'ops',
    what: 'Lists safe ways to simplify your CI, hooks, rules and docs, ranked by cost and risk. Changes nothing itself.',
    when: 'The repo’s rules and hooks have piled up and you want to trim them.',
    status: 'not-tried',
  },
  {
    name: 'context-save',
    pack: 'ops',
    what: 'Saves where you are in a task, so a later session can pick it up.',
    when: 'Stopping for the day halfway through a feature.',
    status: 'overlaps',
    note: 'Overlaps with claude-brain memory and the journal.',
  },
  {
    name: 'context-restore',
    pack: 'ops',
    what: 'Loads what /context-save stored, so you carry on where you left off.',
    when: 'Starting a new session on a half-finished task.',
    status: 'overlaps',
    note: 'Goes with /context-save; overlaps with claude-brain memory and the journal.',
  },
  {
    name: 'eval-plan',
    pack: 'ops',
    what: 'Plans a paid AI test run: sets the pass marks first, tries it for free, then runs a tiny priced pilot before you approve the full cost.',
    when: 'Before spending real money testing prompts or models at scale.',
    status: 'not-tried',
  },
  {
    name: 'health',
    pack: 'ops',
    what: 'Runs the typecheck, lint, tests and dead-code checks and turns them into one 0–10 code health score tracked over time.',
    when: 'You want a quick read on whether the codebase is getting better or worse.',
    status: 'not-tried',
  },
  {
    name: 'learn',
    pack: 'ops',
    what: 'Shows and manages what gstack has learned about this project and your taste.',
    when: 'The agent keeps repeating a mistake you have already corrected.',
    status: 'overlaps',
    note: 'Overlaps with claude-brain memory and the journal.',
  },
  {
    name: 'retro',
    pack: 'ops',
    what: 'A retrospective on recent work: what shipped, patterns, hotspots, test health and three things to improve.',
    when: 'End of the week, to see what you actually got done.',
    status: 'installed',
  },
  {
    name: 'runaway-stopper',
    pack: 'ops',
    what: 'Watches agent threads for ones that are stuck or burning tokens, and stops them safely. Built for the Capy agent platform.',
    when: 'Many agents are running and one seems to be looping.',
    status: 'not-tried',
  },
  {
    name: 'ubicloud',
    pack: 'ops',
    what: 'Runs a heavy build, test suite or eval on a temporary cloud machine that deletes itself afterwards.',
    when: 'A job is too slow or too big to run on your laptop.',
    status: 'not-tried',
  },

  // ── Dev tools ─────────────────────────────────────────────────────────
  {
    name: 'claude-code',
    pack: 'dev-tools',
    what: 'Asks Claude Code for a second opinion from inside another agent (such as Codex): review a diff or challenge a change.',
    when: 'You are working in a non-Claude agent and want Claude to check its work.',
    status: 'not-tried',
    note: 'Ships only as a template (SKILL.md.tmpl).',
  },
  {
    name: 'codex',
    pack: 'dev-tools',
    what: 'Asks OpenAI’s Codex for an outside opinion: a review, a challenge or a consultation.',
    when: 'You want a different AI to double-check Claude’s work.',
    status: 'not-tried',
  },
  {
    name: 'deslop-shared-libs',
    pack: 'dev-tools',
    what: 'Finds helper code that has been copied in several places and reports what could be shared. Report only.',
    when: 'After a busy week, to spot duplicated utilities.',
    status: 'not-tried',
  },
  {
    name: 'devex-review',
    pack: 'dev-tools',
    what: 'Tries a developer product for real (docs, getting-started, CLI) and reports where it is confusing.',
    when: 'You have built a tool other developers will install.',
    status: 'not-tried',
  },
  {
    name: 'diagram',
    pack: 'dev-tools',
    what: 'Turns a plain-English description into a diagram: source, an editable Excalidraw file, and SVG and PNG images.',
    when: 'You need an architecture or flow diagram for docs.',
    status: 'not-tried',
  },
  {
    name: 'digital-twin',
    pack: 'dev-tools',
    what: 'Builds local fake versions of outside services (APIs, webhooks, logins, payments) so end-to-end tests run without real keys.',
    when: 'Testing an integration like Microsoft To Do sync without touching the real account.',
    status: 'not-tried',
  },
  {
    name: 'document-generate',
    pack: 'dev-tools',
    what: 'Writes missing documentation from scratch for a feature, module or whole project.',
    when: 'A part of the code has no docs at all.',
    status: 'not-tried',
  },
  {
    name: 'guard',
    pack: 'dev-tools',
    what: 'Full safety mode: /careful’s warnings plus /freeze’s folder limit together.',
    when: 'A risky session where you want both protections on.',
    status: 'setup',
    note: HOOK_SETUP,
  },
  {
    name: 'make-pdf',
    pack: 'dev-tools',
    what: 'Turns a Markdown file into a PDF with one command.',
    when: 'You need a PDF of a write-up or report.',
    status: 'not-tried',
  },
  {
    name: 'plan-devex-review',
    pack: 'dev-tools',
    what: 'Reviews a plan for how easy it will be for other developers to use (setup, docs, CLI help).',
    when: 'Planning a tool, API or library other people will install.',
    status: 'not-tried',
  },
  {
    name: 'plan-tune',
    pack: 'dev-tools',
    what: 'Tunes how many questions gstack asks you, based on a profile of how you like to work.',
    when: 'gstack keeps asking things you always answer the same way.',
    status: 'not-tried',
  },
  {
    name: 'port',
    pack: 'dev-tools',
    what: 'Plans a big rewrite or language port in small, checked slices instead of one huge PR.',
    when: 'Moving a large codebase to a new language or framework.',
    status: 'not-tried',
  },
  {
    name: 'qa-only',
    pack: 'dev-tools',
    what: 'Like /qa, but only reports the bugs it finds and doesn’t change any code.',
    when: 'You want a bug list to work through yourself.',
    status: 'overlaps',
    note: 'Goes with /qa; overlaps with T3’s preview browser.',
  },
  {
    name: 'spec',
    pack: 'dev-tools',
    what: 'Turns a vague idea into a precise, step-by-step spec or ticket.',
    when: 'You have a rough feature idea and want it written up clearly.',
    status: 'not-tried',
  },
  {
    name: 'test-audit',
    pack: 'dev-tools',
    what: 'Finds tests that cost more than they protect (empty, duplicated or testing test-only code). Report only unless you approve.',
    when: 'The test suite feels slow or bloated.',
    status: 'installed',
  },
  {
    name: 'write-skill',
    pack: 'dev-tools',
    what: 'Writes a new agent skill, or slims down an existing one, without bloat.',
    when: 'You want to turn a repeated workflow into a skill.',
    status: 'not-tried',
  },

  // ── GBrain ────────────────────────────────────────────────────────────
  {
    name: 'setup-gbrain',
    pack: 'gbrain',
    what: 'Installs GBrain, gstack’s optional searchable memory for your code, and connects it to Claude.',
    when: 'Once, if you decide to use GBrain.',
    status: 'not-tried',
  },
  {
    name: 'sync-gbrain',
    pack: 'gbrain',
    what: 'Re-indexes the repo into GBrain and refreshes the search guidance in CLAUDE.md.',
    when: 'After big changes, so GBrain’s search stays current.',
    status: 'not-tried',
  },

  // ── Not in a pack ─────────────────────────────────────────────────────
  {
    name: 'gstack',
    pack: 'none',
    what: 'A router: describe what you want and it picks the right gstack skill.',
    when: 'You don’t remember which command fits.',
    status: 'not-tried',
    note: 'The repo’s root SKILL.md.',
  },
  {
    name: 'connect-chrome',
    pack: 'none',
    what: 'Opens gstack’s Chromium browser with the AI sidebar. Same job as /open-gstack-browser.',
    when: 'You want to watch the agent browse in a visible window.',
    status: 'setup',
    note: BROWSER_SETUP,
  },
]

/** Status filter value: one status, or every command. */
export type GstackStatusFilter = GstackStatus | 'all'

/**
 * Commands matching a status filter and a free-text query. The query is
 * matched case-insensitively against the name, explanation, example and note;
 * a leading slash is ignored so "/qa" finds `qa`.
 */
export function filterGstackCommands(
  commands: readonly GstackCommand[],
  query: string,
  status: GstackStatusFilter,
): GstackCommand[] {
  const q = query.trim().toLowerCase().replace(/^\//, '')
  return commands.filter((c) => {
    if (status !== 'all' && c.status !== status) return false
    if (!q) return true
    return [c.name, c.what, c.when, c.note ?? ''].some((s) => s.toLowerCase().includes(q))
  })
}
