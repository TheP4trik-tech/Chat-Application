// Every person gets their own gradient (picked from their id), all from the
// app's teal/blue/violet family, so avatars are easy to tell apart but still on-brand.
const GRADIENTS = [
    { from: 'teal', to: 'blue' },
    { from: 'blue', to: 'violet' },
    { from: 'cyan', to: 'teal' },
    { from: 'indigo', to: 'cyan' },
    { from: 'violet', to: 'blue' },
]

export function userGradient(userId, deg = 135) {
    const index = Math.abs(Number(userId) || 0) % GRADIENTS.length
    return { ...GRADIENTS[index], deg }
}

export function initials(user) {
    return `${user?.first_name?.[0] ?? ''}${user?.last_name?.[0] ?? ''}`.toUpperCase()
}

// CSS background for a banner in that gradient
export function gradientBackground(gradient) {
    return `linear-gradient(${gradient.deg}deg, var(--mantine-color-${gradient.from}-6), var(--mantine-color-${gradient.to}-6))`
}
