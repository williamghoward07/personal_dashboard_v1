'use client'

import type { ReactNode } from 'react'
import { LayoutGrid } from 'lucide-react'
import { Button } from '@/components/ui/button'

/** The Home heading, query bar and Customise button, shared by both grids. */
export default function HomeHeader({ heading, query, onCustomise }: { heading: ReactNode; query: ReactNode; onCustomise?: () => void }) {
  return (
    <header className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-3 gap-y-2 md:grid-cols-[minmax(0,1fr)_minmax(16rem,32rem)_auto]">
      <div className="col-start-1 row-start-1">{heading}</div>
      <div className="col-span-2 col-start-1 row-start-2 min-w-0 md:col-span-1 md:col-start-2 md:row-start-1">{query}</div>
      {onCustomise && (
        <Button variant="quiet" size="sm" className="col-start-2 row-start-1 md:col-start-3" onClick={onCustomise} title="Arrange, resize and hide widgets">
          <LayoutGrid className="h-3.5 w-3.5" />
          Customise
        </Button>
      )}
    </header>
  )
}
