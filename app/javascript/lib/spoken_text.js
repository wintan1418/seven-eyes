// What the phone's voice is given to say (reader_controller). The server
// narration does the same in Ruby (ChapterNarration.spoken) — keep them alike.

// The KJV prints LORD, GOD, JEHOVAH and some inscriptions ("I AM THAT I AM",
// "HOLINESS TO THE LORD") in capitals; Android's voice spells all-capital
// words out ("L-O-R-D"), so they go to it as ordinary words:
//   - the divine names keep a capital: LORD → Lord, GOD → God, JEHOVAH → Jehovah;
//   - the first word of a run of capitals keeps a capital, the rest are
//     lower-cased ("HOLINESS TO THE LORD" → "Holiness to the Lord");
//   - single letters ("I", "A") and roman numerals ("II", "IV") stay as they are,
//     and anything not purely letters (an apostrophe aside: LORD'S) is untouched.
// Only the spoken copy changes — the page keeps the printed text.
const DIVINE = new Set(["LORD", "GOD", "JEHOVAH", "JAH"])
const ROMAN = /^M{0,4}(CM|CD|D?C{0,3})(XC|XL|L?X{0,3})(IX|IV|V?I{0,3})$/
// A word: letters/digits/underscore, optionally joined by apostrophes (LORD'S).
const WORD = /[\p{L}\p{N}_]+(?:['’][\p{L}\p{N}_]+)*/gu
const CAPS = /^\p{Lu}+(?:['’]\p{Lu}+)*$/u

function capitalise(word) {
  return word.charAt(0) + word.slice(1).toLowerCase()
}

export function spokenText(text) {
  let previousCaps = false // was the word before this one in capitals?
  return String(text || "").replace(WORD, (word) => {
    const caps = CAPS.test(word)
    const wasInRun = previousCaps
    previousCaps = caps
    if (!caps) return word
    const letters = word.replace(/['’]/g, "")
    if (letters.length < 2) return word
    const base = word.split(/['’]/)[0]
    if (DIVINE.has(base)) return capitalise(word)
    if (ROMAN.test(letters)) return word
    return wasInRun ? word.toLowerCase() : capitalise(word)
  })
}

// "2 Kings" → "Second Kings", so the voice doesn't say "two Kings".
const ORDINALS = { 1: "First", 2: "Second", 3: "Third" }
export function spokenBook(name) {
  return spokenText(String(name || "").replace(/^([123])\s+/, (_, n) => `${ORDINALS[n]} `))
}
