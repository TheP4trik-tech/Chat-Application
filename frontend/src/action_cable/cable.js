import * as ActionCable from '@rails/actioncable'

let cable = null
// getting users token, sending via secured websocket in header to our backend
// then websocket will be open until expires/users lognout
export function getCable() {
    if (!cable) {
        const rawToken = localStorage.getItem('token')
        if (!rawToken) return null

        const jwt = rawToken.replace(/^Bearer\s+/i, '')
        cable = ActionCable.createConsumer('ws://localhost:3000/cable')
        cable.addSubProtocol(jwt)
    }
    return cable
}

export function disconnectCable() {
    if (cable) {
        cable.disconnect()
        cable = null
    }
}

