/** Décimaux exacts pour la validation locale : évite le piège 0,3 − 0,2 ≠ 0,1 en flottants. */
interface Decimal { coefficient: bigint; exponent: number }
const pattern = /^[+-]?(?:[0-9]+(?:[.,][0-9]*)?|[.,][0-9]+)(?:[eE][+-]?[0-9]{1,3})?$/
function parse(text: string): Decimal | null {
  const value = text.trim().replace(',', '.')
  if (value.length > 64 || !pattern.test(value)) return null
  const [mantissa, power = '0'] = value.toLowerCase().split('e')
  const [integer, fraction = ''] = mantissa!.replace(/^[+-]/, '').split('.')
  const sign = mantissa!.startsWith('-') ? -1n : 1n
  const coefficient = sign * BigInt(`${integer || '0'}${fraction}`)
  const exponent = Number(power) - fraction.length
  return { coefficient, exponent }
}
function align(a: Decimal, b: Decimal): [bigint,bigint,number] {
  const e = Math.min(a.exponent,b.exponent)
  return [a.coefficient * 10n ** BigInt(a.exponent-e), b.coefficient * 10n ** BigInt(b.exponent-e), e]
}
function abs(x: bigint) { return x < 0n ? -x : x }
function compare(a: Decimal,b: Decimal): number { const [x,y] = align(a,b); return x < y ? -1 : x > y ? 1 : 0 }
function bounded(value: Decimal): boolean {
  const magnitude = { ...value, coefficient: abs(value.coefficient) }
  return magnitude.coefficient === 0n || (compare(magnitude,{coefficient:1n,exponent:-100}) >= 0 && compare(magnitude,{coefficient:1n,exponent:100}) <= 0)
}
export function validNumericInput(value: unknown): value is string {
  if (typeof value !== 'string' || value.length > 64) return false
  const parsed = parse(value)
  return parsed !== null && bounded(parsed)
}
export function validNumericValue(value: unknown): value is number {
  return typeof value === 'number' && Number.isFinite(value) && validNumericInput(String(value))
}
export function numericMatches(selected: string, answer: number, tolerance = 0): boolean {
  if (!validNumericInput(selected) || !validNumericValue(answer) || !validNumericValue(tolerance) || tolerance < 0) return false
  const [x,y,e] = align(parse(selected)!,parse(String(answer))!)
  return compare({coefficient:abs(x-y),exponent:e},parse(String(tolerance))!) <= 0
}
