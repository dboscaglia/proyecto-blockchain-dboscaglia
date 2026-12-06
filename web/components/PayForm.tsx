'use client'

import { useEffect, useState } from 'react'
import { useAccount, useReadContract, useWriteContract, useWaitForTransactionReceipt } from 'wagmi'
import { formatUnits, keccak256, parseEventLogs, parseUnits, toHex } from 'viem'
import { GATEWAY, MERCHANT, TOKEN } from '@/lib/contracts'

export function PayForm() {
  const { address, isConnected } = useAccount()
  const [input, setInput] = useState('10')

  const { data: decimals } = useReadContract({ ...TOKEN, functionName: 'decimals' })
  const { data: symbol } = useReadContract({ ...TOKEN, functionName: 'symbol' })
  const { data: balance, refetch: refetchBalance } = useReadContract({
    ...TOKEN,
    functionName: 'balanceOf',
    args: address ? [address] : undefined,
    query: { enabled: !!address },
  })
  const { data: allowance, refetch: refetchAllowance } = useReadContract({
    ...TOKEN,
    functionName: 'allowance',
    args: address ? [address, GATEWAY.address] : undefined,
    query: { enabled: !!address },
  })

  const approve = useWriteContract()
  const pay = useWriteContract()
  const approveReceipt = useWaitForTransactionReceipt({ hash: approve.data })
  const payReceipt = useWaitForTransactionReceipt({ hash: pay.data })

  // TODO 1: al confirmarse el approve, releer el allowance
  useEffect(() => {
    if (approveReceipt.isSuccess) refetchAllowance()
  }, [approveReceipt.isSuccess, refetchAllowance])

  // TODO 2: al confirmarse el pago, releer saldo y allowance
  useEffect(() => {
    if (payReceipt.isSuccess) {
      refetchBalance()
      refetchAllowance()
    }
  }, [payReceipt.isSuccess, refetchBalance, refetchAllowance])

  if (!isConnected) return <p>Conectá tu wallet para pagar.</p>
  if (decimals === undefined) return <p>Cargando token...</p>

  // TODO 3: si el texto no es un número válido, el monto queda inválido en vez de romper la página
  let amount: bigint | undefined
  try {
    amount = parseUnits(input || '0', decimals)
  } catch {
    amount = undefined
  }
  const validAmount = amount !== undefined && amount > 0n
  const needsApproval = (allowance ?? 0n) < (amount ?? 0n)
  const insufficient = validAmount && (balance ?? 0n) < amount!

  // TODO 4
  const onApprove = () => {
    if (!validAmount) return
    approve.writeContract({ ...TOKEN, functionName: 'approve', args: [GATEWAY.address, amount!] })
  }

  // TODO 5: orderRef único por pago (el contrato revierte con OrderAlreadyPaid si se repite)
  const onPay = () => {
    if (!validAmount) return
    const orderRef = keccak256(toHex(crypto.randomUUID()))
    pay.writeContract({ ...GATEWAY, functionName: 'pay', args: [MERCHANT, amount!, orderRef] })
  }

  // TODO 8: ocupado mientras se espera la firma o la confirmación
  const busy = approve.isPending || approveReceipt.isLoading || pay.isPending || payReceipt.isLoading

  // TODO 10: id del recibo desde el evento PaymentReceived
  const receiptId = payReceipt.isSuccess
    ? parseEventLogs({ abi: GATEWAY.abi, logs: payReceipt.data.logs, eventName: 'PaymentReceived' })[0]?.args
        .receiptId
    : undefined

  // TODO 9
  const error = approve.error ?? pay.error

  return (
    <section style={{ display: 'grid', gap: 12 }}>
      {/* TODO 6 */}
      <p>
        Saldo: {formatUnits(balance ?? 0n, decimals)} {symbol}
      </p>

      <label style={{ display: 'grid', gap: 4 }}>
        Monto a pagar ({symbol})
        <input
          value={input}
          onChange={(e) => setInput(e.target.value)}
          inputMode="decimal"
          disabled={busy}
          aria-invalid={!validAmount}
        />
      </label>
      {!validAmount && <p role="alert">Ingresá un monto válido mayor a 0.</p>}
      {insufficient && <p role="alert">Saldo insuficiente.</p>}

      {/* TODO 7 */}
      {needsApproval ? (
        <button onClick={onApprove} disabled={busy || !validAmount}>
          {approve.isPending ? 'Firmá en tu wallet...' : approveReceipt.isLoading ? 'Confirmando...' : '1. Aprobar'}
        </button>
      ) : (
        <button onClick={onPay} disabled={busy || !validAmount || insufficient}>
          {pay.isPending ? 'Firmá en tu wallet...' : payReceipt.isLoading ? 'Confirmando...' : '2. Pagar'}
        </button>
      )}

      {error && <p role="alert">Error: {error.message.split('\n')[0]}</p>}

      {payReceipt.isSuccess && (
        <p>
          Pago confirmado{receiptId !== undefined && <> · recibo NFT #{receiptId.toString()}</>} ·{' '}
          <a href={`https://sepolia.basescan.org/tx/${pay.data}`} target="_blank" rel="noreferrer">
            ver transacción
          </a>
        </p>
      )}
    </section>
  )
}
