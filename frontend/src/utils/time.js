const pad = (number) => String(number).padStart(2, '0')

function daysAgo(date) {
    const now = new Date()
    const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate())
    const startOfDate = new Date(date.getFullYear(), date.getMonth(), date.getDate())
    return Math.round((startOfToday - startOfDate) / 86400000)
}

// Under a message bubble: "11:23" for today, "28.10" for older messages
export function formatMessageTime(dateString) {
    const date = new Date(dateString)
    if (daysAgo(date) === 0) return `${pad(date.getHours())}:${pad(date.getMinutes())}`
    return `${date.getDate()}.${date.getMonth() + 1}`
}

// "Queued" / "Delivered" under a bubble: "14:02:05" today, "28.10 14:02:05" older
export function formatReceiptTime(dateString) {
    const date = new Date(dateString)
    const time = `${pad(date.getHours())}:${pad(date.getMinutes())}:${pad(date.getSeconds())}`
    return daysAgo(date) === 0 ? time : `${date.getDate()}.${date.getMonth() + 1} ${time}`
}

// Full date + time, used as a hover tooltip
export function formatFullDate(dateString) {
    const date = new Date(dateString)
    return `${date.getDate()}. ${date.getMonth() + 1}. ${date.getFullYear()} ${pad(date.getHours())}:${pad(date.getMinutes())}`
}

// Day separator inside a chat: "Today", "Yesterday", "28. 10. 2026"
export function formatDayLabel(dateString) {
    const date = new Date(dateString)
    const diff = daysAgo(date)
    if (diff === 0) return 'Today'
    if (diff === 1) return 'Yesterday'
    return `${date.getDate()}. ${date.getMonth() + 1}. ${date.getFullYear()}`
}

// Chat list: "14:05" today, "Yesterday", "Mon" this week, otherwise "3. 12. 2026"
export function formatChatTime(dateString) {
    if (!dateString) return ''
    const date = new Date(dateString)
    const diff = daysAgo(date)
    if (diff === 0) return `${pad(date.getHours())}:${pad(date.getMinutes())}`
    if (diff === 1) return 'Yesterday'
    if (diff < 7) return date.toLocaleDateString([], { weekday: 'short' })
    return `${date.getDate()}. ${date.getMonth() + 1}. ${date.getFullYear()}`
}

// "3. 12. 2026"
export function formatDate(dateString) {
    const date = new Date(dateString)
    return `${date.getDate()}. ${date.getMonth() + 1}. ${date.getFullYear()}`
}

export function isSameDay(a, b) {
    const first = new Date(a)
    const second = new Date(b)
    return first.toDateString() === second.toDateString()
}
