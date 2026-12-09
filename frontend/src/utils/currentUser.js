import { useEffect, useState } from 'react'
import { disconnectCable } from '../action_cable/cable.js'
import { stopInbox } from '../action_cable/inbox.js'

const USER_CHANGED = 'current-user-changed'

// The logged-in user, as saved at login ({ id, first_name, last_name, avatar_url }), or null.
// try/catch: a broken string in localStorage must not crash the whole page.
export function getCurrentUser() {
    try {
        return JSON.parse(localStorage.getItem('user'))
    } catch {
        return null
    }
}

// Saves the public fields of the logged-in user and notifies components that show them.
// The navbar stays mounted between pages, so without the event it would keep the old name/avatar.
export function saveCurrentUser(user) {
    const { id, first_name, last_name, avatar_url = null } = user
    localStorage.setItem('user', JSON.stringify({ id, first_name, last_name, avatar_url }))
    window.dispatchEvent(new Event(USER_CHANGED))
}

// Like getCurrentUser(), but re-renders the component when saveCurrentUser() runs
export function useCurrentUser() {
    const [user, setUser] = useState(getCurrentUser)
    useEffect(() => {
        const update = () => setUser(getCurrentUser())
        window.addEventListener(USER_CHANGED, update)
        return () => window.removeEventListener(USER_CHANGED, update)
    }, [])
    return user
}

// Everything that has to happen when the session ends (logout, deleted account)
export function clearSession() {
    stopInbox()
    disconnectCable()
    localStorage.removeItem('token')
    localStorage.removeItem('user')
}
