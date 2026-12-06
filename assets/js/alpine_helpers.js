window.copyTextToClipboard = async (text) => {
  // Navigator clipboard api needs a secure context (https)
  if (navigator.clipboard && window.isSecureContext) {
    await navigator.clipboard.writeText(text)
  } else {
    const textArea = document.createElement('textarea')
    textArea.value = text
    // Move textarea out of the viewport so it's not visible
    textArea.style.position = 'absolute'
    textArea.style.left = '-999999px'

    document.body.prepend(textArea)
    textArea.select()

    try {
      document.execCommand('copy')
    } catch (error) {
      console.error(error)
    } finally {
      textArea.remove()
    }
  }
}

window.copyWithCallbacks = async (text, onCopy, onAfterDelay, delay = 4000) => {
  await window.copyTextToClipboard(text)
  onCopy()
  setTimeout(onAfterDelay, delay)
}

window.markVersionAsSeen = (versionString) => {
  localStorage.setItem('seenVersion', versionString)
}

window.isVersionSeen = (versionString) => {
  return localStorage.getItem('seenVersion') === versionString
}

// Live results for the header search box. Shows a few matching sources and media
// items while typing; pressing enter still submits to the full search page.
window.liveSearch = (suggestionsUrl, initialTerm = '') => ({
  term: initialTerm,
  open: false,
  results: { sources: [], media: [] },
  controller: null,

  hasResults() {
    return this.results.sources.length > 0 || this.results.media.length > 0
  },

  async fetchResults() {
    const term = this.term.trim()

    if (term.length < 2) {
      this.results = { sources: [], media: [] }
      this.open = false
      return
    }

    // Cancel the request for an earlier keystroke so its response can't arrive
    // after, and overwrite, the results for the current term
    if (this.controller) this.controller.abort()
    this.controller = new AbortController()

    try {
      const response = await fetch(`${suggestionsUrl}?q=${encodeURIComponent(term)}`, {
        signal: this.controller.signal
      })

      if (!response.ok) return

      this.results = await response.json()
      this.open = this.hasResults()
    } catch (error) {
      if (error.name !== 'AbortError') console.error(error)
    }
  }
})

window.dispatchFor = (elementOrId, eventName, detail = {}) => {
  const element =
    typeof elementOrId === 'string' ? document.getElementById(elementOrId) : elementOrId

  // This is needed to ensure the DOM has updated before dispatching the event.
  // Doing so ensures that the latest DOM state is what's sent to the server
  setTimeout(() => {
    element.dispatchEvent(new Event(eventName, { bubbles: true, detail }))
  }, 0)
}
