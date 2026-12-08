import { getCable } from "./cable.js"

export function subscribeToChat(roomId, callbacks) {
    const cable = getCable()
    if (!cable) return null
    return cable.subscriptions.create({ channel: 'ChatChannel', room_id: roomId }, callbacks)

}
