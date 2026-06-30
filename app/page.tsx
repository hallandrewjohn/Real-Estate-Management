import Link from 'next/link'
import { Home, Building2, Users, ArrowRight } from 'lucide-react'

const verticals = [
  {
    href: '/rentals',
    icon: Building2,
    title: 'Rentals',
    desc: 'Rent tracking, expenses, leases, tenant comms, maintenance.',
    status: 'In progress — Phase 1',
  },
  {
    href: '/residence',
    icon: Home,
    title: 'Primary Residence',
    desc: 'Maintenance schedule, appliance & paint data, project log.',
    status: 'Planned — Phase 5',
  },
  {
    href: '/hoa',
    icon: Users,
    title: 'HOA',
    desc: 'Documents, budget, cash position, reserve study, to-dos.',
    status: 'Planned — Phase 5',
  },
]

export default function DashboardPage() {
  return (
    <div className="max-w-5xl">
      <h1 className="text-2xl font-semibold text-gray-900">Real Estate Management</h1>
      <p className="mt-1 text-sm text-gray-500">
        Phase 0 scaffold deployed. Rent tracking is next.
      </p>

      <div className="mt-6 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {verticals.map((v) => (
          <Link
            key={v.href}
            href={v.href}
            className="group rounded-xl border border-gray-200 bg-white p-5 shadow-sm transition hover:border-gray-300 hover:shadow"
          >
            <div className="flex items-center gap-3">
              <span className="rounded-lg bg-gray-100 p-2 text-gray-700">
                <v.icon size={20} />
              </span>
              <h2 className="font-medium text-gray-900">{v.title}</h2>
            </div>
            <p className="mt-3 text-sm text-gray-600">{v.desc}</p>
            <div className="mt-4 flex items-center justify-between">
              <span className="text-xs text-gray-400">{v.status}</span>
              <ArrowRight size={16} className="text-gray-300 transition group-hover:text-gray-600" />
            </div>
          </Link>
        ))}
      </div>
    </div>
  )
}
