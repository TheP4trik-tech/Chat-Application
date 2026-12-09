import { useEffect, useRef } from 'react'
import { notifications } from '@mantine/notifications'
import { IconInbox } from '@tabler/icons-react'
import { startInbox, stopInbox, useInboxMessages } from '../action_cable/inbox.js'
import { getCurrentUser } from '../utils/currentUser.js'

// Messages that waited in your RabbitMQ queue while you were offline arrive in one burst
// right after login (backlog: true). Collect them for a moment, then show one summary.
const COLLECT_MS = 800

function describe(messages) {
    const roomCount = messages.filter(message => message.room_id).length
    const senders = [...new Set(messages.filter(message => message.chat_id).map(message => message.sender?.first_name))]
    const parts = []
    if (roomCount) parts.push(`${roomCount} in the main room`)
    if (senders.length) parts.push(`private from ${senders.join(', ')}`)
    return parts.join(' · ')
}

// Mounted once in the logged-in layout: opens the inbox for the session, closes it on logout/leave.
function InboxNotifier() {
    const pending = useRef([])
    const timer = useRef(null)

    useEffect(() => {
        startInbox()
        return () => {
            stopInbox()
            clearTimeout(timer.current)
        }
    }, [])

    useInboxMessages((message) => {
        // Your own messages also pass through your inbox (for your other tabs); not news to you
        if (!message.backlog || message.sender_id === getCurrentUser()?.id) return
        pending.current.push(message)
        clearTimeout(timer.current)
        timer.current = setTimeout(() => {
            const messages = pending.current
            pending.current = []
            notifications.show({
                title: `${messages.length} new message${messages.length === 1 ? '' : 's'} while you were away`,
                message: describe(messages),
                icon: <IconInbox size={18} />,
                color: 'teal',
                radius: 'lg',
                autoClose: 7000,
            })
        }, COLLECT_MS)
    })

    return null
}

export default InboxNotifier
