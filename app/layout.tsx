import type { Metadata } from 'next'
import './globals.css'
import AuthProvider from '@/components/AuthProvider'
import Sidebar from '@/components/Sidebar'

export const metadata: Metadata = {
  title: 'Real Estate Management',
  description: 'Rentals, residence, and HOA management',
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className="flex min-h-screen bg-gray-50">
        <AuthProvider>
          <Sidebar />
          <main className="flex-1 p-4 md:p-6 pt-14 md:pt-6 md:ml-[200px] overflow-auto min-w-0">
            {children}
          </main>
        </AuthProvider>
      </body>
    </html>
  )
}
