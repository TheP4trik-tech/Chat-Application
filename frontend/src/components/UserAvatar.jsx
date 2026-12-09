import { Avatar } from '@mantine/core'
import { initials, userGradient } from '../utils/avatar.js'

// Round avatar: the person's photo (user.avatar_url) if they uploaded one, otherwise
// their initials in their own gradient. Mantine falls back to the initials by itself
// when src is null or the image fails to load.
// ring = white outline, used when the avatar overlaps a banner.
function UserAvatar({ user, size = 44, ring = false, ...props }) {
    return (
        <Avatar
            size={size}
            radius={999}
            variant="gradient"
            gradient={userGradient(user?.id)}
            src={user?.avatar_url || null}
            alt={user ? `${user.first_name} ${user.last_name}` : undefined}
            {...props}
            style={{ ...(ring ? { boxShadow: '0 0 0 4px var(--mantine-color-body)' } : {}), ...props.style }}
        >
            {initials(user)}
        </Avatar>
    )
}

export default UserAvatar
