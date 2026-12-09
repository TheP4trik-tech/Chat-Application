import { Link, useLocation, useNavigate } from 'react-router'
import { motion } from 'framer-motion'
import { ActionIcon, Box, Group, Menu, Text, ThemeIcon, Tooltip, UnstyledButton, useMantineColorScheme } from '@mantine/core'
import {
    IconChevronDown,
    IconLogout,
    IconMessageCircle2Filled,
    IconMessages,
    IconMoon,
    IconSettings,
    IconSun,
    IconUserCircle,
    IconUsers,
    IconWorld,
} from '@tabler/icons-react'
import { apiFetch } from '../api.js'
import { clearSession, useCurrentUser } from '../utils/currentUser.js'
import { textGradient } from '../utils/textGradient.js'
import { glassSurface } from '../theme.js'
import UserAvatar from './UserAvatar.jsx'

const links = [
    { to: '/room', label: 'Main room', icon: IconWorld },
    { to: '/chats', label: 'Chats', icon: IconMessages },
    { to: '/users', label: 'People', icon: IconUsers },
    { to: '/profile', label: 'Profile', icon: IconUserCircle },
    { to: '/settings', label: 'Settings', icon: IconSettings },
]

// A single chat (/chat/5) still belongs to the "Chats" tab
function isActive(pathname, to) {
    if (to === '/room') return pathname === '/room' || pathname.startsWith('/room/')
    if (to === '/chats') return pathname === '/chats' || pathname.startsWith('/chat/')
    return pathname === to
}

// Desktop: pill-shaped group of links. The gradient "bubble" behind the active
// link slides to the new one thanks to framer-motion's shared layoutId.
function DesktopNav({ pathname }) {
    return (
        <Group
            gap={4}
            p={4}
            visibleFrom="sm"
            style={{
                borderRadius: 999,
                background: 'light-dark(rgba(255,255,255,0.7), rgba(255,255,255,0.04))',
                border: '1px solid var(--mantine-color-default-border)',
            }}
        >
            {links.map(({ to, label, icon: Icon }) => {
                const active = isActive(pathname, to)
                return (
                    <UnstyledButton
                        key={to}
                        component={Link}
                        to={to}
                        px="md"
                        py={7}
                        style={{ position: 'relative', borderRadius: 999 }}
                    >
                        {active && (
                            <motion.div
                                layoutId="nav-active-pill"
                                transition={{ type: 'spring', stiffness: 420, damping: 34 }}
                                style={{
                                    position: 'absolute',
                                    inset: 0,
                                    borderRadius: 999,
                                    background: 'linear-gradient(120deg, var(--mantine-color-teal-6), var(--mantine-color-blue-6))',
                                    boxShadow: '0 4px 14px rgba(18, 184, 134, 0.3)',
                                }}
                            />
                        )}
                        <Group gap={6} wrap="nowrap" style={{ position: 'relative' }}>
                            <Icon size={16} color={active ? 'white' : 'var(--mantine-color-dimmed)'} />
                            <Text size="sm" fw={600} c={active ? 'white' : 'dimmed'}>
                                {label}
                            </Text>
                        </Group>
                    </UnstyledButton>
                )
            })}
        </Group>
    )
}

// Mobile: app-style tab bar fixed to the bottom of the screen
function MobileTabBar({ pathname }) {
    return (
        <Box
            component="nav"
            hiddenFrom="sm"
            style={{
                ...glassSurface,
                position: 'fixed',
                left: 0,
                right: 0,
                bottom: 0,
                zIndex: 100,
                height: 'var(--app-bottom-h)',
                paddingBottom: 'env(safe-area-inset-bottom)',
                borderTop: '1px solid var(--mantine-color-default-border)',
                display: 'grid',
                gridTemplateColumns: `repeat(${links.length}, 1fr)`,
            }}
        >
            {links.map(({ to, label, icon: Icon }) => {
                const active = isActive(pathname, to)
                return (
                    <UnstyledButton
                        key={to}
                        component={Link}
                        to={to}
                        style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 4 }}
                    >
                        <Box style={{ position: 'relative', width: 52, height: 30, display: 'grid', placeItems: 'center' }}>
                            {active && (
                                <motion.div
                                    layoutId="tab-active-pill"
                                    transition={{ type: 'spring', stiffness: 420, damping: 34 }}
                                    style={{
                                        position: 'absolute',
                                        inset: 0,
                                        borderRadius: 999,
                                        background: 'linear-gradient(120deg, var(--mantine-color-teal-6), var(--mantine-color-blue-6))',
                                    }}
                                />
                            )}
                            <Icon size={20} color={active ? 'white' : 'var(--mantine-color-dimmed)'} style={{ position: 'relative' }} />
                        </Box>
                        <Text size="11px" fw={active ? 700 : 500} c={active ? undefined : 'dimmed'}>
                            {label}
                        </Text>
                    </UnstyledButton>
                )
            })}
        </Box>
    )
}

function Navbar() {
    const location = useLocation()
    const navigate = useNavigate()
    const { colorScheme, setColorScheme } = useMantineColorScheme()
    const isDark = colorScheme === 'dark'
    const user = useCurrentUser()

    const handleLogout = async () => {
        await apiFetch('/api/v1/logout', { method: 'DELETE' })
        clearSession()
        navigate('/auth')
    }

    return (
        <>
            <Box
                component="header"
                px={{ base: 'md', sm: 'xl' }}
                style={{
                    ...glassSurface,
                    position: 'sticky',
                    top: 0,
                    zIndex: 100,
                    height: 'var(--app-top-h)',
                    display: 'flex',
                    alignItems: 'center',
                    borderBottom: '1px solid var(--mantine-color-default-border)',
                }}
            >
                <Group justify="space-between" wrap="nowrap" w="100%">
                    {/* Same logo as the public navbar */}
                    <Group gap={10} component={Link} to="/room" wrap="nowrap" style={{ textDecoration: 'none', color: 'inherit' }}>
                        <motion.div whileHover={{ rotate: -8, scale: 1.08 }} transition={{ type: 'spring', stiffness: 300, damping: 15 }}>
                            <ThemeIcon size={36} radius="xl" variant="gradient" gradient={{ from: 'teal', to: 'blue', deg: 45 }}>
                                <IconMessageCircle2Filled size={20} />
                            </ThemeIcon>
                        </motion.div>
                        <Text fw={700} size="xl" style={textGradient('teal', 'blue', 45)}>
                            Chattero
                        </Text>
                    </Group>

                    <DesktopNav pathname={location.pathname} />

                    <Group gap="xs" wrap="nowrap">
                        <Tooltip label={isDark ? 'Light mode' : 'Dark mode'} withArrow>
                            <ActionIcon
                                onClick={() => setColorScheme(isDark ? 'light' : 'dark')}
                                variant="light"
                                color="teal"
                                size="lg"
                                radius="xl"
                                aria-label="Toggle color scheme"
                            >
                                {isDark ? <IconSun size={18} /> : <IconMoon size={18} />}
                            </ActionIcon>
                        </Tooltip>

                        <Menu position="bottom-end" radius="md" shadow="md" width={220} withArrow>
                            <Menu.Target>
                                <UnstyledButton aria-label="Account menu" style={{ borderRadius: 999 }}>
                                    <Group gap={6} wrap="nowrap">
                                        <UserAvatar user={user} size={36} />
                                        <IconChevronDown size={14} color="var(--mantine-color-dimmed)" />
                                    </Group>
                                </UnstyledButton>
                            </Menu.Target>
                            <Menu.Dropdown>
                                <Group gap="sm" px="sm" py="xs" wrap="nowrap">
                                    <UserAvatar user={user} size={34} />
                                    <div style={{ minWidth: 0 }}>
                                        <Text size="sm" fw={600} truncate>
                                            {user?.first_name} {user?.last_name}
                                        </Text>
                                        <Text size="xs" c="dimmed">
                                            Signed in
                                        </Text>
                                    </div>
                                </Group>
                                <Menu.Divider />
                                <Menu.Item component={Link} to="/profile" leftSection={<IconUserCircle size={16} />}>
                                    Profile
                                </Menu.Item>
                                <Menu.Item component={Link} to="/settings" leftSection={<IconSettings size={16} />}>
                                    Settings
                                </Menu.Item>
                                <Menu.Divider />
                                <Menu.Item color="red" onClick={handleLogout} leftSection={<IconLogout size={16} />}>
                                    Log out
                                </Menu.Item>
                            </Menu.Dropdown>
                        </Menu>
                    </Group>
                </Group>
            </Box>

            <MobileTabBar pathname={location.pathname} />
        </>
    )
}

export default Navbar
