// Message composer: Enter sends, Shift+Enter makes a new line; keep the newest message in view
document.addEventListener("keydown", (event) => {
  const field = event.target
  if (!field.matches?.("#composer textarea")) return
  if (event.key === "Enter" && !event.shiftKey && !event.isComposing) {
    event.preventDefault()
    if (field.value.trim() !== "") field.form.requestSubmit()
  }
})

export function scrollToBottom() {
  const list = document.getElementById("messages")
  if (list) list.scrollTop = list.scrollHeight
}

document.addEventListener("turbo:load", scrollToBottom)
