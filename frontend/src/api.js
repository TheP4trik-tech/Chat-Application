import { clearSession } from './utils/currentUser.js'

export async function apiFetch(url, options = {}) {
    const token = localStorage.getItem('token')
    const response = await fetch(url, {...options, headers: {...options.headers, Authorization: token}})
    if (response.status === 401) {
        // Token expired or was revoked (logout on another device, password change):
        // end the whole session (token, user, WebSocket), not just the token
        clearSession()
        window.location.href = '/auth?reason=expired'
    }
    return  response

}
