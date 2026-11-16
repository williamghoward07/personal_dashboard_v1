import { describe, expect, it } from 'vitest'
import {
  countLabel,
  dueValue,
  nextAgendaFact,
  nextDueFact,
  progressFact,
  quietFact,
  studyPriorityFact,
} from './compact-facts'

const TODAY = '2026-11-16'

describe('dueValue', () => {
  it('phrases due days relative to today', () => {
    expect(dueValue('2026-11-16', TODAY)).toBe('Today')
    expect(dueValue('2026-11-17', TODAY)).toBe('Tomorrow')
    expect(dueValue('2026-11-26', TODAY)).toBe('In 10 days')
    expect(dueValue('2026-11-15', TODAY)).toBe('1 day overdue')
    expect(dueValue('2026-11-13', TODAY)).toBe('3 days overdue')
  })
})

describe('countLabel', () => {
  it('pluralises', () => {
    expect(countLabel(1, 'follow-up')).toBe('1 follow-up')
    expect(countLabel(0, 'follow-up')).toBe('0 follow-ups')
    expect(countLabel(2, 'saved chat')).toBe('2 saved chats')
  })
})

describe('nextDueFact', () => {
  it('uses the first dated item', () => {
    expect(nextDueFact([{ title: 'Undated', dueOn: null }, { title: 'Essay', dueOn: '2026-11-18' }], TODAY, 'Nothing due'))
      .toEqual({ value: 'In 2 days', detail: 'Essay', tone: 'default' })
  })

  it('is quiet with nothing dated', () => {
    expect(nextDueFact([], TODAY, 'Nothing due')).toEqual(quietFact('Nothing due'))
  })
})

describe('studyPriorityFact', () => {
  const essay = { title: 'Essay', dueOn: '2026-11-20' }
  const reading = { title: 'Week 8 reading', dueOn: '2026-11-17' }

  it('puts overdue deadlines first', () => {
    expect(studyPriorityFact({ deadlines: [essay], overdue: [{ title: 'Quiz', dueOn: '2026-11-14' }], prep: [] }, TODAY))
      .toEqual({ value: '1 overdue', detail: 'Quiz', tone: 'alert' })
  })

  it('then the next deadline', () => {
    expect(studyPriorityFact({ deadlines: [essay], overdue: [], prep: [reading] }, TODAY))
      .toEqual({ value: 'In 4 days', detail: 'Essay', tone: 'default' })
  })

  it('then prep, labelled as prep', () => {
    expect(studyPriorityFact({ deadlines: [], overdue: [], prep: [reading] }, TODAY))
      .toEqual({ value: 'Tomorrow', detail: 'Prep: Week 8 reading', tone: 'default' })
  })

  it('is quiet when there is nothing', () => {
    expect(studyPriorityFact({ deadlines: [], overdue: [], prep: [] }, TODAY).tone).toBe('muted')
  })
})

describe('nextAgendaFact', () => {
  // 10:30 London (GMT in November).
  const now = new Date('2026-11-16T10:30:00Z')

  it('skips events that have already started today and shows the next time', () => {
    const fact = nextAgendaFact([
      ['2026-11-16', [
        { title: 'Lecture', start: '2026-11-16T09:00:00Z' },
        { title: 'Seminar', start: '2026-11-16T14:00:00Z' },
        { title: 'Bins', start: null },
      ]],
    ], now)
    expect(fact).toEqual({ value: '14:00', detail: 'Seminar', tone: 'default' })
  })

  it('shows an untimed item today as "Today"', () => {
    expect(nextAgendaFact([['2026-11-16', [{ title: 'Essay due', start: null }]]], now))
      .toEqual({ value: 'Today', detail: 'Essay due', tone: 'default' })
  })

  it('falls through to later days, in date order', () => {
    const fact = nextAgendaFact([
      ['2026-11-19', [{ title: 'Field trip', start: null }]],
      ['2026-11-17', [{ title: 'Tutorial', start: '2026-11-17T11:00:00Z' }]],
      ['2026-11-16', [{ title: 'Lecture', start: '2026-11-16T09:00:00Z' }]],
    ], now)
    expect(fact).toEqual({ value: 'Tomorrow', detail: '11:00 · Tutorial', tone: 'default' })
  })

  it('names days after tomorrow', () => {
    expect(nextAgendaFact([['2026-11-19', [{ title: 'Field trip', start: null }]]], now))
      .toEqual({ value: 'Thu 19 Nov', detail: 'Field trip', tone: 'default' })
  })

  it('ignores past days and is quiet when nothing is on', () => {
    expect(nextAgendaFact([['2026-11-15', [{ title: 'Old', start: null }]]], now)).toEqual(quietFact('Nothing scheduled'))
  })
})

describe('progressFact', () => {
  it('shows done of total', () => {
    expect(progressFact(2, 5, 'habits today')).toEqual({ value: '2/5', detail: 'habits today', tone: 'default' })
    expect(progressFact(0, 0, 'habits today')).toEqual(quietFact('No habits today'))
  })
})
