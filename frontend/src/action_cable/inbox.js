import { useEffect, useRef } from 'react'
import { getCable } from './cable.js'

// One InboxChannel subscription per tab, for the whole logged-in session.
// The server consumes this user's RabbitMQ inbox queue and pushes every message here:
// room messages and private ones alike. Pages just listen for the ones they care about.
let subscription = null
const listeners = new Set()

export function startInbox() {
    if (subscription) return
    const cable = getCable()
    if (!cable) return
    subscription = cable.subscriptions.create({ channel: 'InboxChannel' }, {
        received: (message) => listeners.forEach(listener => listener(message)),
    })
}

export function stopInbox() {
    subscription?.unsubscribe()
    subscription = null
}

// Calls `handler(message)` for every inbox message while the component is mounted.
// The ref means the newest handler is used without re-registering on every render.
export function useInboxMessages(handler) {
    const latest = useRef(handler)
    useEffect(() => { latest.current = handler })
    useEffect(() => {
        const listener = (message) => latest.current(message)
        listeners.add(listener)
        return () => { listeners.delete(listener) }
    }, [])
}
