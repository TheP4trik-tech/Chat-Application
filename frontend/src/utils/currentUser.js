import { disconnectCable } from '../action_cable/cable.js'

// The logged-in user, as saved by AuthPage at login ({ id, first_name, last_name }), or null.
// try/catch: a broken string in localStorage must not crash the whole page.
export function getCurrentUser() {
    try {
        return JSON.parse(localStorage.getItem('user'))
    } catch {
        return null
    }
}

// Everything that has to happen when the session ends (logout, deleted account)
export function clearSession() {
    disconnectCable()
    localStorage.removeItem('token')
    localStorage.removeItem('user')
}
