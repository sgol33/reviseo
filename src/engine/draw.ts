/** Tirage de démonstration local. En ligne, seul PostgreSQL sélectionne les questions.
 * La première compétence sert de catégorie principale ; l'ordre de la banque est conservé. */
export function drawQuestions<T extends { skills: string[] }>(bank: readonly T[], count: number, random = Math.random): T[] {
  if (!Number.isInteger(count) || count < 1 || count > bank.length) throw new Error('Taille de tirage invalide.')
  const groups = new Map<string, {item:T;index:number;random:number}[]>()
  bank.forEach((item,index) => {
    const key = item.skills[0] ?? ''
    if (!groups.has(key)) groups.set(key,[])
    groups.get(key)!.push({item,index,random:random()})
  })
  const ranked = [...groups.values()].flatMap(group => group.sort((a,b)=>a.random-b.random)
    .map((entry,rank)=>({...entry,rank,random:random()})))
  return ranked.sort((a,b)=>a.rank-b.rank || a.random-b.random).slice(0,count)
    .sort((a,b)=>a.index-b.index).map(entry=>entry.item)
}
