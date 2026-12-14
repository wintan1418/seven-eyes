import { Controller } from "@hotwired/stimulus"

// The landing page and /projection. The pages read top to bottom without this;
// it only adds:
//   - sections rising gently into place as they come into view (.mk-rise),
//   - the shelf's numbers counting up once,
//   - the engravings drifting a little slower than the page.
// All of it is skipped when the visitor asks for reduced motion.
export default class extends Controller {
  static targets = ["count", "drift"]

  connect() {
    this.still = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (this.still || !("IntersectionObserver" in window)) return

    this.element.classList.add("mk-moving")
    this.observer = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) return
        entry.target.classList.add("is-in")
        if (this.countTargets.includes(entry.target)) this.countUp(entry.target)
        this.observer.unobserve(entry.target)
      })
    }, { rootMargin: "0px 0px -8% 0px", threshold: 0.12 })
    this.element.querySelectorAll(".mk-rise").forEach((el) => this.observer.observe(el))
    this.countTargets.forEach((el) => this.observer.observe(el))

    if (this.hasDriftTarget) {
      this.onScroll = () => {
        if (this.frame) return
        this.frame = requestAnimationFrame(() => {
          this.frame = null
          const y = Math.min(window.scrollY, 1200)
          this.driftTargets.forEach((el) => { el.style.transform = `translate3d(0, ${y * 0.18}px, 0)` })
        })
      }
      window.addEventListener("scroll", this.onScroll, { passive: true })
    }
  }

  disconnect() {
    this.observer?.disconnect()
    if (this.onScroll) window.removeEventListener("scroll", this.onScroll)
    cancelAnimationFrame(this.frame)
  }

  // 0 → 343,551 over about a second, easing out.
  countUp(el) {
    const end = Number(el.dataset.count)
    if (!end) return
    const started = performance.now()
    const step = (now) => {
      const t = Math.min(1, (now - started) / 1100)
      const eased = 1 - Math.pow(1 - t, 3)
      el.textContent = Math.round(end * eased).toLocaleString("en-US")
      if (t < 1) requestAnimationFrame(step)
    }
    requestAnimationFrame(step)
  }
}
