'use client'

import Link from 'next/link'
import { usePathname } from 'next/navigation'
import { useState } from 'react'
import {
  LayoutDashboard, Building2, Home, Users, DollarSign,
  FileText, Wrench, Settings, Menu, X,
} from 'lucide-react'

const nav = [
  { href: '/', label: 'Dashboard', icon: LayoutDashboard },
  { href: '/rentals', label: 'Rentals', icon: Building2 },
  { href: '/finances', label: 'Finances', icon: DollarSign },
  { href: '/documents', label: 'Documents', icon: FileText },
  { href: '/maintenance', label: 'Maintenance', icon: Wrench },
  { href: '/residence', label: 'Residence', icon: Home },
  { href: '/hoa', label: 'HOA', icon: Users },
  { href: '/settings', label: 'Settings', icon: Settings },
]

export default function Sidebar() {
  const pathname = usePathname()
  const [open, setOpen] = useState(false)

  return (
    <>
      {/* Mobile hamburger */}
      <button
        onClick={() => setOpen(!open)}
        className="fixed left-3 top-3 z-50 rounded-md bg-white p-2 shadow md:hidden"
        aria-label="Toggle menu"
      >
        {open ? <X size={20} /> : <Menu size={20} />}
      </button>

      <aside
        className={`fixed inset-y-0 left-0 z-40 w-[200px] border-r border-gray-200 bg-white px-3 py-4
          transition-transform md:translate-x-0 ${open ? 'translate-x-0' : '-translate-x-full'}`}
      >
        <div className="px-2 pb-4 text-sm font-semibold text-gray-900">Real Estate</div>
        <nav className="space-y-1">
          {nav.map((item) => {
            const active = pathname === item.href
            return (
              <Link
                key={item.href}
                href={item.href}
                onClick={() => setOpen(false)}
                className={`flex items-center gap-3 rounded-md px-3 py-2 text-sm transition
                  ${active ? 'bg-gray-900 text-white' : 'text-gray-700 hover:bg-gray-100'}`}
              >
                <item.icon size={18} />
                {item.label}
              </Link>
            )
          })}
        </nav>
      </aside>
    </>
  )
}
