import { NextAuthOptions, getServerSession } from 'next-auth'
import GoogleProvider from 'next-auth/providers/google'
import { query } from './db'

declare module 'next-auth' {
  interface Session {
    user: { name?: string; email?: string; image?: string; role?: string }
  }
}

declare module 'next-auth/jwt' {
  interface JWT {
    role?: string
    email?: string
    name?: string
    picture?: string
  }
}

export const authOptions: NextAuthOptions = {
  providers: [
    GoogleProvider({
      clientId: process.env.GOOGLE_CLIENT_ID!,
      clientSecret: process.env.GOOGLE_CLIENT_SECRET!,
    }),
  ],
  callbacks: {
    async signIn({ user }) {
      if (!user.email) return false
      const result = await query('SELECT id FROM users WHERE email = $1', [user.email])
      return result.rows.length > 0
    },
    async jwt({ token, user, trigger }) {
      if (user?.email || trigger === 'signIn') {
        const email = user?.email ?? token.email
        if (email) {
          const result = await query('SELECT role, name FROM users WHERE email = $1', [email])
          if (result.rows.length > 0) {
            token.role = result.rows[0].role
            if (result.rows[0].name) {
              token.name = result.rows[0].name
            }
          }
          await query(
            'UPDATE users SET last_login = NOW(), avatar_url = $1 WHERE email = $2',
            [token.picture ?? null, email]
          )
        }
      }
      return token
    },
    async session({ session, token }) {
      if (session.user) {
        session.user.role = token.role
        session.user.email = token.email
        session.user.name = token.name
        session.user.image = token.picture
      }
      return session
    },
  },
}

export async function requireAdmin() {
  const session = await getServerSession(authOptions)
  if (!session?.user?.role || session.user.role !== 'admin') {
    return null
  }
  return session
}
