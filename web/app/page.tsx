import { ConnectButton } from '@rainbow-me/rainbowkit'
import { PayForm } from '@/components/PayForm'

export default function Home() {
  return (
    <main style={{ maxWidth: 560, margin: '48px auto', padding: 16, display: 'grid', gap: 24 }}>
      <h1>Pasarela de pagos KSM TRACE</h1>
      <ConnectButton />
      <PayForm />
    </main>
  )
}
