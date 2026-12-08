import { Avatar } from '@mantine/core'
import { initials, userGradient } from '../utils/avatar.js'

// Round avatar with the person's initials in their own gradient.
// ring = white outline, used when the avatar overlaps a banner.
function UserAvatar({ user, size = 44, ring = false, ...props }) {
    return (
        <Avatar
            size={size}
            radius={999}
            variant="gradient"
            gradient={userGradient(user?.id)}
            {...props}
            style={{ ...(ring ? { boxShadow: '0 0 0 4px var(--mantine-color-body)' } : {}), ...props.style }}
        >
            {initials(user)}
        </Avatar>
    )
}

export default UserAvatar
