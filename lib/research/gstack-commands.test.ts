import { describe, expect, it } from 'vitest'
import { GSTACK_COMMANDS, GSTACK_PACKS, filterGstackCommands } from './gstack-commands'

// Every skill at gstack commit ae125f2: each top-level folder with a SKILL.md,
// plus `claude-code` (template only) and the root `/gstack` router. If this
// list changes, the bank was refreshed against a new commit.
const UPSTREAM = `autoplan benchmark benchmark-models browse build-check canary captain careful
ci-audit claude-code codex complexity-killer connect-chrome context-restore context-save
design-consultation design-html design-motion design-review design-shotgun design-taste
deslop-shared-libs devex-review diagram digital-twin document-generate document-release
eval-plan freeze gstack gstack-upgrade guard health ios-clean ios-design-review ios-fix
ios-qa ios-sync land-and-deploy landing-report learn make-pdf merge-queue modernize
office-hours open-gstack-browser pair-agent plan-ceo-review plan-design-review
plan-devex-review plan-eng-review plan-tune port qa qa-only retro review runaway-stopper
scrape setup-browser-cookies setup-deploy setup-gbrain ship skillify spec sync-gbrain
test-audit ubicloud unfreeze write-skill`.split(/\s+/)

// Pack of every packed skill, from packs/skill-packs.json at ae125f2.
const UPSTREAM_PACKS: Record<string, string> = {
  'autoplan': 'core',
  'benchmark': 'ops',
  'benchmark-models': 'ops',
  'browse': 'browser',
  'build-check': 'release',
  'canary': 'release',
  'captain': 'ops',
  'careful': 'core',
  'ci-audit': 'ops',
  'claude-code': 'dev-tools',
  'codex': 'dev-tools',
  'complexity-killer': 'ops',
  'context-restore': 'ops',
  'context-save': 'ops',
  'design-consultation': 'design',
  'design-html': 'design',
  'design-motion': 'design',
  'design-review': 'design',
  'design-shotgun': 'design',
  'design-taste': 'design',
  'deslop-shared-libs': 'dev-tools',
  'devex-review': 'dev-tools',
  'diagram': 'dev-tools',
  'digital-twin': 'dev-tools',
  'document-generate': 'dev-tools',
  'document-release': 'release',
  'eval-plan': 'ops',
  'freeze': 'core',
  'gstack-upgrade': 'release',
  'guard': 'dev-tools',
  'health': 'ops',
  'ios-clean': 'ios',
  'ios-design-review': 'ios',
  'ios-fix': 'ios',
  'ios-qa': 'ios',
  'ios-sync': 'ios',
  'land-and-deploy': 'release',
  'landing-report': 'release',
  'learn': 'ops',
  'make-pdf': 'dev-tools',
  'merge-queue': 'release',
  'modernize': 'release',
  'office-hours': 'core',
  'open-gstack-browser': 'browser',
  'pair-agent': 'browser',
  'plan-ceo-review': 'core',
  'plan-design-review': 'design',
  'plan-devex-review': 'dev-tools',
  'plan-eng-review': 'core',
  'plan-tune': 'dev-tools',
  'port': 'dev-tools',
  'qa': 'core',
  'qa-only': 'dev-tools',
  'retro': 'ops',
  'review': 'core',
  'runaway-stopper': 'ops',
  'scrape': 'browser',
  'setup-browser-cookies': 'browser',
  'setup-deploy': 'release',
  'setup-gbrain': 'gbrain',
  'ship': 'core',
  'skillify': 'browser',
  'spec': 'dev-tools',
  'sync-gbrain': 'gbrain',
  'test-audit': 'dev-tools',
  'ubicloud': 'ops',
  'unfreeze': 'core',
  'write-skill': 'dev-tools',
}

describe('GSTACK_COMMANDS', () => {
  it('covers every upstream skill exactly once', () => {
    const names = GSTACK_COMMANDS.map((c) => c.name)
    expect(new Set(names).size).toBe(names.length)
    expect([...names].sort()).toEqual([...UPSTREAM].sort())
  })

  it('puts every command in a known pack, and every pack has commands', () => {
    const packIds = GSTACK_PACKS.map((p) => p.id)
    for (const c of GSTACK_COMMANDS) expect(packIds).toContain(c.pack)
    for (const id of packIds) expect(GSTACK_COMMANDS.some((c) => c.pack === id)).toBe(true)
  })

  it('matches gstack\'s own pack for every packed skill', () => {
    const packed = Object.fromEntries(
      GSTACK_COMMANDS.filter((c) => c.pack !== 'none').map((c) => [c.name, c.pack]),
    )
    expect(packed).toEqual(UPSTREAM_PACKS)
  })

  it('marks exactly the five lean installs as installed', () => {
    const installed = GSTACK_COMMANDS.filter((c) => c.status === 'installed').map((c) => c.name)
    expect(installed.sort()).toEqual(['office-hours', 'plan-design-review', 'plan-eng-review', 'retro', 'test-audit'])
  })
})

describe('filterGstackCommands', () => {
  it('returns everything for an empty query and "all"', () => {
    expect(filterGstackCommands(GSTACK_COMMANDS, '  ', 'all')).toHaveLength(GSTACK_COMMANDS.length)
  })

  it('ignores a leading slash and case', () => {
    const names = filterGstackCommands(GSTACK_COMMANDS, '/OFFICE-HOURS', 'all').map((c) => c.name)
    expect(names).toEqual(['office-hours'])
  })

  it('searches the explanation and note, not just the name', () => {
    const names = filterGstackCommands(GSTACK_COMMANDS, 'code-review', 'all').map((c) => c.name)
    expect(names).toContain('review')
  })

  it('combines the query with the status filter', () => {
    const hits = filterGstackCommands(GSTACK_COMMANDS, 'plan', 'installed')
    expect(hits.map((c) => c.name).sort()).toEqual(['plan-design-review', 'plan-eng-review'])
  })
})
