// node --test test/javascript — what the phone's voice is told to say
// (app/javascript/lib/spoken_text.js). QA board, 27 Nov 2026: Android's
// voice spelled "L-O-R-D", and chapters weren't announced.
import { test } from "node:test"
import assert from "node:assert/strict"
import { spokenText, spokenBook } from "../../app/javascript/lib/spoken_text.js"

test("capitalised words are read as words, not letters", () => {
  assert.equal(spokenText("And the LORD said unto Jehu"), "And the Lord said unto Jehu")
  assert.equal(spokenText("Thus saith the Lord GOD;"), "Thus saith the Lord God;")
  assert.equal(spokenText("KING OF KINGS, AND LORD OF LORDS."), "King of kings, and Lord of lords.")
  assert.equal(spokenText("And the LORD'S house"), "And the Lord's house")
  assert.equal(spokenText("JEHOVAH is his name"), "Jehovah is his name")
})

test("KJV 2 Kings 9: LORD, GOD and Lord GOD", () => {
  assert.equal(
    spokenText("Thus saith the LORD God of Israel, I have anointed thee king over the people of the LORD"),
    "Thus saith the Lord God of Israel, I have anointed thee king over the people of the Lord"
  )
  assert.equal(spokenText("O Lord GOD, thou hast begun"), "O Lord God, thou hast begun")
  assert.equal(spokenText("GOD"), "God")
})

test("inscriptions in capitals read as a sentence", () => {
  assert.equal(spokenText("I AM THAT I AM: and he said, Thus shalt thou say"), "I am that I am: and he said, Thus shalt thou say")
  assert.equal(spokenText("HOLINESS TO THE LORD."), "Holiness to the Lord.")
  assert.equal(spokenText("MENE, MENE, TEKEL, UPHARSIN."), "Mene, mene, tekel, upharsin.")
  assert.equal(spokenText("THE LORD OUR RIGHTEOUSNESS."), "The Lord our righteousness.")
})

test("roman numerals, single letters and tokens that aren't plain words are left alone", () => {
  assert.equal(spokenText("Psalm II and III, part IV, book XII"), "Psalm II and III, part IV, book XII")
  assert.equal(spokenText("A psalm of David. I will praise thee"), "A psalm of David. I will praise thee")
  assert.equal(spokenText("KJV2 and B2B and 3:16"), "KJV2 and B2B and 3:16")
})

test("ordinary words, single capitals and the word I are left alone", () => {
  assert.equal(spokenText("I am the Lord thy God. A man of Israel."), "I am the Lord thy God. A man of Israel.")
  assert.equal(spokenText(""), "")
  assert.equal(spokenText(null), "")
  const plain = "In the beginning God created the heaven and the earth."
  assert.equal(spokenText(plain), plain)
})

test("numbered books are said the way people say them", () => {
  assert.equal(spokenBook("2 Kings"), "Second Kings")
  assert.equal(spokenBook("1 John"), "First John")
  assert.equal(spokenBook("3 John"), "Third John")
  assert.equal(spokenBook("Genesis"), "Genesis")
  assert.equal(spokenBook("2 KINGS"), "Second Kings")
})
