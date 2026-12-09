// Copies queued_at/delivered_at from a newer copy of the same message (the inbox one)
export function withReceipt(message, update) {
    return {
        ...message,
        queued_at: message.queued_at ?? update.queued_at,
        delivered_at: message.delivered_at ?? update.delivered_at,
    }
}
