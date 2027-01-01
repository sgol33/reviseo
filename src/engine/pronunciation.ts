/** Classe les voix effectivement proposées par le navigateur, sans inventer
 * de voix ni supposer qu'un service de synthèse donné est installé. */
export interface VoiceInfo { voiceURI: string; name: string; lang: string; localService: boolean }
export function englishVoices<T extends VoiceInfo>(voices: readonly T[]): T[] {
  const hasEnhancedName = (voice: VoiceInfo) => /natural|enhanced|premium|neural|siri/i.test(voice.name)
  const unique = new Map<string,T>()
  for (const voice of voices) {
    if (/^en(?:[-_]|$)/i.test(voice.lang) && !unique.has(voice.voiceURI)) unique.set(voice.voiceURI,voice)
  }
  return [...unique.values()].sort((a,b) =>
    Number(hasEnhancedName(b))-Number(hasEnhancedName(a)) ||
    Number(b.localService)-Number(a.localService) ||
    a.lang.localeCompare(b.lang) || a.name.localeCompare(b.name))
}
export function pronounceable(text: string): string {
  return text.replace(/\bsth\b/gi,'something').replace(/\bsb\b/gi,'somebody')
    .replace(/\s*\+\s*(?:adjective|adj\.?)/gi,'')
    .replace(/\s*(?:…|\.{3})\s*/g,', ').replace(/\s+/g,' ').trim()
}
