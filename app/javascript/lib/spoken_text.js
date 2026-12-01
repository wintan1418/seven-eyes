// What the phone's voice is given to say (reader_controller).

// The KJV prints LORD, GOD and some inscriptions ("KING OF KINGS") in
// capitals; Android's voice spells all-capital words out ("L-O-R-D"), so
// they go to it as ordinary words.
export function spokenText(text) {
  return String(text || "").replace(/\b[A-Z][A-Z']+\b/g, (word) => word.charAt(0) + word.slice(1).toLowerCase())
}

// "2 Kings" → "Second Kings", so the voice doesn't say "two Kings".
const ORDINALS = { 1: "First", 2: "Second", 3: "Third" }
export function spokenBook(name) {
  return String(name || "").replace(/^([123])\s+/, (_, n) => `${ORDINALS[n]} `)
}
