// The server renders <time datetime="…UTC…" data-local-time="time|short">; show it in the
// browser's own timezone. "time" = 11:23, "short" = 11:23 today, otherwise 28.10.
export function formatLocal(date, format = "time") {
  const time = date.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })
  if (format === "time" || date.toDateString() === new Date().toDateString()) return time
  return `${date.getDate()}.${date.getMonth() + 1}`
}

export function localizeTimes(root = document) {
  root.querySelectorAll("time[data-local-time]").forEach((el) => {
    el.textContent = formatLocal(new Date(el.getAttribute("datetime")), el.dataset.localTime)
  })
}

document.addEventListener("turbo:load", () => localizeTimes())
