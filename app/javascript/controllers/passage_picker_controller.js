import { Controller } from "@hotwired/stimulus"
import { openInPane } from "../lib/open_verse"

// The passage sheet: Old/New Testament tabs, a filter box, tap a book → its
// chapter grid → that chapter's verse grid ("Whole chapter" or a verse) →
// loads in the pane. Typing a full reference ("jn 3:16", "rom 8") and pressing
// Enter loads it directly — the server's ReferenceParser does the reading.
// Browsing is client-side: chapter counts come from the book buttons, verse
// counts per chapter from the `verses` value ({ "Genesis": [31, 25, …] }).
// Loading reuses the pane's own form: set pane[reference], requestSubmit().
export default class extends Controller {
  static targets = ["query", "books", "book", "chapters", "chapterGrid", "bookTitle",
                    "verses", "verseGrid", "verseTitle", "tab", "testament", "empty"]
  static values = { verses: Object }

  // sheet:opened → start fresh on the books of the current testament.
  reset(event) {
    this.paneId = event?.detail?.paneId || this.element.dataset.paneId || this._primaryPaneId()
    this.queryTarget.value = ""
    this.filter()
    const current = this._currentBook()
    this.showTestament(current?.dataset.testament || "old")
    this.bookTargets.forEach(b => b.classList.toggle("is-current", b === current))
    this._showBooks()
    if (current) requestAnimationFrame(() => current.scrollIntoView({ block: "center" }))
  }

  tab(event) {
    this.showTestament(event.currentTarget.dataset.testament)
  }

  showTestament(testament) {
    this.tabTargets.forEach(t => t.setAttribute("aria-selected", String(t.dataset.testament === testament)))
    this.testamentTargets.forEach(t => { t.hidden = !this._filtering && t.dataset.testament !== testament })
  }

  filter() {
    const q = this._norm(this.queryTarget.value).replace(/\d+[:.]?\d*$/, "").replace(/^(\d)?([a-z]*).*$/, "$1$2")
    this._filtering = q.length > 0
    let shown = 0
    this.bookTargets.forEach(b => {
      const match = !q || b.dataset.keys.split(" ").some(k => k.startsWith(q))
      b.hidden = !match
      if (match) shown++
    })
    this.element.querySelector("[role=tablist]")?.toggleAttribute("hidden", this._filtering)
    if (this._filtering) this.testamentTargets.forEach(t => { t.hidden = !t.querySelector("[data-passage-picker-target='book']:not([hidden])") })
    else this.showTestament(this.tabTargets.find(t => t.getAttribute("aria-selected") === "true")?.dataset.testament || "old")
    this.emptyTarget.hidden = shown > 0
    this._showBooks()
  }

  // Enter in the filter box: a full reference loads exactly as typed (a verse
  // ref shows that verse); a single matching book opens its chapters.
  submit(event) {
    event.preventDefault()
    const raw = this.queryTarget.value.trim()
    if (!raw) return
    if (/\d\s*$|\d[:.]\d/.test(raw) && /[a-z]/i.test(raw)) return this.loadExact(raw)
    const visible = this.bookTargets.filter(b => !b.hidden)
    if (visible.length >= 1) this.openBook(visible[0])
  }

  pickBook(event) {
    this.openBook(event.currentTarget)
  }

  openBook(book) {
    this._book = book.dataset.name
    const count = parseInt(book.dataset.chapters, 10)
    if (count === 1) return this.openChapter(this._book, 1)
    this.bookTitleTarget.textContent = this._book
    const grid = this.chapterGridTarget
    grid.replaceChildren()
    const current = this._currentChapter(this._book)
    for (let n = 1; n <= count; n++) {
      const b = document.createElement("button")
      b.type = "button"
      b.className = "ui-chapter" + (n === current ? " is-current" : "")
      b.textContent = n
      b.dataset.action = "passage-picker#pickChapter"
      grid.appendChild(b)
    }
    this._showChapters()
    grid.querySelector(".is-current, button")?.focus({ preventScroll: true })
  }

  pickChapter(event) {
    this.openChapter(this._book, parseInt(event.currentTarget.textContent, 10))
  }

  // A chapter → its verses: "Whole chapter" first, then 1…N. Without verse
  // data for the chapter, open the whole chapter straight away.
  openChapter(bookName, chapter) {
    const count = this.hasVersesValue ? (this.versesValue[bookName] || [])[chapter - 1] : 0
    if (!count || count < 1) return this.load(`${bookName} ${chapter}`)

    this.verseTitleTarget.textContent = `${bookName} ${chapter}`
    const grid = this.verseGridTarget
    grid.replaceChildren()

    const whole = document.createElement("button")
    whole.type = "button"
    whole.className = "ui-chapter is-whole"
    whole.textContent = "Whole chapter"
    whole.dataset.reference = `${bookName} ${chapter}`
    whole.dataset.action = "passage-picker#pickVerse"
    grid.appendChild(whole)

    for (let n = 1; n <= count; n++) {
      const b = document.createElement("button")
      b.type = "button"
      b.className = "ui-chapter"
      b.textContent = n
      b.dataset.reference = `${bookName} ${chapter}:${n}`
      b.dataset.action = "passage-picker#pickVerse"
      grid.appendChild(b)
    }
    this._showVerses()
    grid.querySelector("button")?.focus({ preventScroll: true })
  }

  pickVerse(event) {
    this.load(event.currentTarget.dataset.reference)
  }

  back() {
    this._showBooks()
  }

  backToChapters() {
    if (this.hasChaptersTarget && !this.chapterGridTarget.children.length && this._book) {
      // One-chapter book: there is no chapter grid to go back to — reopen books.
      return this._showBooks()
    }
    this._showChapters()
  }

  // The verse grid: "John 3" opens the whole chapter; "John 3:16" opens the
  // chapter scrolled to (and remembering) verse 16 — the same "open at verse"
  // path search results and cross-refs use, so a downloaded Bible answers it
  // offline too.
  load(reference) {
    const frame = document.getElementById(`pane_${this.paneId || this._primaryPaneId()}`)
    if (!frame) return
    window.dispatchEvent(new CustomEvent("sheet:close", { detail: { id: "passage" } }))
    openInPane(frame, reference)
  }

  // A reference typed into the filter box loads exactly as written (a verse ref
  // shows that one verse), through the pane's own form.
  loadExact(reference) {
    const frame = document.getElementById(`pane_${this.paneId || this._primaryPaneId()}`)
    const input = frame?.querySelector("input[name='pane[reference]']")
    if (!input?.form) return
    input.value = reference
    window.dispatchEvent(new CustomEvent("sheet:close", { detail: { id: "passage" } }))
    input.form.requestSubmit()
  }

  _showBooks() {
    this.booksTarget.hidden = false
    if (this.hasChaptersTarget) this.chaptersTarget.hidden = true
    if (this.hasVersesTarget) this.versesTarget.hidden = true
  }

  _showChapters() {
    this.booksTarget.hidden = true
    this.chaptersTarget.hidden = false
    if (this.hasVersesTarget) this.versesTarget.hidden = true
    this.chaptersTarget.scrollTop = 0
  }

  _showVerses() {
    this.booksTarget.hidden = true
    if (this.hasChaptersTarget) this.chaptersTarget.hidden = true
    this.versesTarget.hidden = false
    this.versesTarget.scrollTop = 0
  }

  _primaryPaneId() {
    return document.querySelector(".ps-workspace .ps-pane")?.id?.replace("pane_", "")
  }

  _meta() {
    return document.getElementById(`pane_${this.paneId || this._primaryPaneId()}`)?.querySelector(".rd-pane-meta")
  }

  _currentBook() {
    const label = this._meta()?.dataset.referenceLabel || ""
    return this.bookTargets.find(b => label === b.dataset.name || label.startsWith(`${b.dataset.name} `))
  }

  _currentChapter(bookName) {
    const label = this._meta()?.dataset.referenceLabel || ""
    if (!label.startsWith(`${bookName} `)) return null
    return parseInt(label.slice(bookName.length + 1), 10) || null
  }

  _norm(s) { return s.toLowerCase().replace(/[\s.]/g, "") }
}
