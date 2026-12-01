// node --test test/javascript — what the phone's voice is told to say
// (app/javascript/lib/spoken_text.js). QA board, 27 Nov 2026: Android's
// voice spelled "L-O-R-D", and chapters weren't announced.
import { test } from "node:test"
import assert from "node:assert/strict"
import { spokenText, spokenBook } from "../../app/javascript/lib/spoken_text.js"

test("capitalised words are read as words, not letters", () => {
  assert.equal(spokenText("And the LORD said unto Jehu"), "And the Lord said unto Jehu")
  assert.equal(spokenText("Thus saith the Lord GOD;"), "Thus saith the Lord God;")
  assert.equal(spokenText("KING OF KINGS, AND LORD OF LORDS."), "King Of Kings, And Lord Of Lords.")
})

test("ordinary words, single capitals and the word I are left alone", () => {
  assert.equal(spokenText("I am the Lord thy God. A man of Israel."), "I am the Lord thy God. A man of Israel.")
  assert.equal(spokenText(""), "")
})

test("numbered books are said the way people say them", () => {
  assert.equal(spokenBook("2 Kings"), "Second Kings")
  assert.equal(spokenBook("1 John"), "First John")
  assert.equal(spokenBook("3 John"), "Third John")
  assert.equal(spokenBook("Genesis"), "Genesis")
})
