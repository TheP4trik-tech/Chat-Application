import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router'
import { motion } from 'framer-motion'
import { Badge, Box, Button, Group, Paper, SimpleGrid, Skeleton, Stack, Text, TextInput, ThemeIcon } from '@mantine/core'
import { IconCalendar, IconMessageCircle2, IconSearch, IconSend2, IconUsers } from '@tabler/icons-react'
import { apiFetch } from '../api.js'
import { formatDate } from '../utils/time.js'
import { PageHeader, PageShell } from '../components/AppPage.jsx'
import { glassSurface } from '../theme.js'
import UserAvatar from '../components/UserAvatar.jsx'
import { gradientBackground, userGradient } from '../utils/avatar.js'

function UserCard({ user, hasChat, opening, onOpenChat, index }) {
    const gradient = userGradient(user.id, 120)
    return (
        <motion.div
            initial={{ opacity: 0, y: 16 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.3, delay: Math.min(index, 8) * 0.04, ease: 'easeOut' }}
            whileHover={{ y: -6 }}
            style={{ height: '100%' }}
        >
            <Paper withBorder radius="lg" style={{ ...glassSurface, overflow: 'hidden', height: '100%' }}>
                {/* Banner in this person's own gradient, with soft "bubble" shapes */}
                <Box
                    h={72}
                    style={{
                        position: 'relative',
                        overflow: 'hidden',
                        background: gradientBackground(gradient),
                    }}
                >
                    <Box style={{ position: 'absolute', top: -20, right: 24, width: 70, height: 70, borderRadius: '50%', background: 'rgba(255,255,255,0.14)' }} />
                    <Box style={{ position: 'absolute', bottom: -26, right: -10, width: 90, height: 90, borderRadius: '50%', background: 'rgba(255,255,255,0.1)' }} />
                    {hasChat && (
                        <Badge
                            variant="white"
                            color="teal"
                            radius="xl"
                            size="sm"
                            leftSection={<IconMessageCircle2 size={11} />}
                            style={{ position: 'absolute', top: 10, right: 10 }}
                        >
                            In your chats
                        </Badge>
                    )}
                </Box>

                <Stack gap={4} px="lg" pb="lg" mt={-32}>
                    <UserAvatar user={user} size={64} ring />
                    <Text fw={700} size="lg" mt="xs" truncate>
                        {user.first_name} {user.last_name}
                    </Text>
                    <Group gap={6} c="dimmed">
                        <IconCalendar size={14} />
                        <Text size="sm" c="dimmed">
                            Joined {formatDate(user.created_at)}
                        </Text>
                    </Group>

                    <Button
                        mt="md"
                        fullWidth
                        radius="xl"
                        variant={hasChat ? 'light' : 'gradient'}
                        color="teal"
                        gradient={{ from: 'teal', to: 'blue', deg: 60 }}
                        loading={opening}
                        onClick={onOpenChat}
                        leftSection={hasChat ? <IconMessageCircle2 size={16} /> : <IconSend2 size={16} />}
                    >
                        {hasChat ? 'Open chat' : `Say hi to ${user.first_name}`}
                    </Button>
                </Stack>
            </Paper>
        </motion.div>
    )
}

function UserCardSkeleton() {
    return (
        <Paper withBorder radius="lg" style={{ ...glassSurface, overflow: 'hidden' }}>
            <Skeleton height={72} radius={0} />
            <Stack gap="xs" p="lg">
                <Skeleton circle height={64} mt={-48} />
                <Skeleton height={16} width="60%" />
                <Skeleton height={12} width="40%" />
                <Skeleton height={36} radius="xl" mt="sm" />
            </Stack>
        </Paper>
    )
}

function Users() {
    const [users, setUsers] = useState([])
    const [chatUserIds, setChatUserIds] = useState(new Set())
    const [loading, setLoading] = useState(true)
    const [search, setSearch] = useState('')
    const [openingId, setOpeningId] = useState(null)
    const navigate = useNavigate()

    useEffect(() => {
        // Users + my chats, so each card knows if we already talk to that person
        Promise.all([
            apiFetch('/api/v1/users').then(response => response.json()),
            apiFetch('/api/v1/chats').then(response => response.json()),
        ])
            .then(([usersData, chatsData]) => {
                setUsers(usersData.users)
                setChatUserIds(new Set(chatsData.chats.map(chat => chat.other_user.id)))
            })
            .finally(() => setLoading(false))
    }, [])

    // Backend returns the existing chat if there already is one, otherwise creates it
    const openChat = async (recipientId) => {
        setOpeningId(recipientId)
        try {
            const response = await apiFetch('/api/v1/chats', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ recipient_id: recipientId }),
            })
            if (response.ok) {
                const data = await response.json()
                navigate(`/chat/${data.chat.id}`)
            }
        } finally {
            setOpeningId(null)
        }
    }

    const filteredUsers = users.filter(user =>
        `${user.first_name} ${user.last_name}`.toLowerCase().includes(search.toLowerCase())
    )

    return (
        <PageShell>
            <PageHeader
                eyebrow="People"
                title="Find someone to"
                highlight="talk to"
                description="Everyone on Chattero. Start a conversation, or jump back into one you already have."
                right={
                    !loading && (
                        <Badge variant="light" color="blue" radius="xl" size="lg" leftSection={<IconUsers size={14} />}>
                            {users.length} {users.length === 1 ? 'person' : 'people'}
                        </Badge>
                    )
                }
            />

            <TextInput
                placeholder="Search by name..."
                leftSection={<IconSearch size={16} />}
                radius="xl"
                size="md"
                mb="xl"
                w={{ base: '100%', sm: 360 }}
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                styles={{ input: glassSurface }}
            />

            <SimpleGrid cols={{ base: 1, xs: 2, md: 3 }} spacing="lg">
                {loading && [0, 1, 2].map(index => <UserCardSkeleton key={index} />)}

                {filteredUsers.map((user, index) => (
                    <UserCard
                        key={user.id}
                        user={user}
                        index={index}
                        hasChat={chatUserIds.has(user.id)}
                        opening={openingId === user.id}
                        onOpenChat={() => openChat(user.id)}
                    />
                ))}
            </SimpleGrid>

            {!loading && filteredUsers.length === 0 && (
                <Stack align="center" gap="xs" py={60}>
                    <ThemeIcon size={56} radius="xl" variant="light" color="teal">
                        <IconUsers size={28} />
                    </ThemeIcon>
                    <Text fw={600} mt="xs">
                        {users.length === 0 ? 'Nobody else is here yet' : 'Nobody matches that name'}
                    </Text>
                </Stack>
            )}
        </PageShell>
    )
}

export default Users
