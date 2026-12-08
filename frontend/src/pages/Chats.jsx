import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router'
import { Box, Button, Group, Skeleton, Stack, Text, TextInput, ThemeIcon, UnstyledButton } from '@mantine/core'
import { IconMessageCirclePlus, IconMessages, IconSearch } from '@tabler/icons-react'
import { apiFetch } from '../api.js'
import { subscribeToChat } from '../action_cable/chat_channel.js'
import { getCurrentUser } from '../utils/currentUser.js'
import { formatChatTime } from '../utils/time.js'
import { PageHeader, PageShell, SectionCard } from '../components/AppPage.jsx'
import { glassSurface } from '../theme.js'
import UserAvatar from '../components/UserAvatar.jsx'

function lastActivity(chat) {
    return new Date(chat.last_message?.created_at ?? chat.created_at)
}

function ChatRow({ chat, currentUserId, onClick }) {
    const { other_user: user, last_message: lastMessage } = chat
    const isMine = lastMessage?.sender_id === currentUserId

    return (
        <UnstyledButton
            onClick={onClick}
            px="md"
            py="sm"
            className="chat-row"
            style={{ display: 'block', width: '100%', borderRadius: 'var(--mantine-radius-md)' }}
        >
            <Group wrap="nowrap" gap="md">
                <UserAvatar user={user} size={52} />

                <Box style={{ flex: 1, minWidth: 0 }}>
                    <Group justify="space-between" wrap="nowrap" gap="xs">
                        <Text fw={700} truncate>
                            {user.first_name} {user.last_name}
                        </Text>
                        <Text size="xs" c="dimmed" style={{ flexShrink: 0 }}>
                            {formatChatTime(lastMessage?.created_at ?? chat.created_at)}
                        </Text>
                    </Group>
                    {lastMessage ? (
                        <Text size="sm" c="dimmed" truncate>
                            {isMine && <Text span inherit fw={600} c="teal">You: </Text>}
                            {lastMessage.content}
                        </Text>
                    ) : (
                        <Text size="sm" c="dimmed" fs="italic" truncate>
                            No messages yet. Say hi!
                        </Text>
                    )}
                </Box>
            </Group>
        </UnstyledButton>
    )
}

function ChatRowSkeleton() {
    return (
        <Group wrap="nowrap" gap="md" px="md" py="sm">
            <Skeleton circle height={52} />
            <Stack gap={8} style={{ flex: 1 }}>
                <Skeleton height={14} width="40%" />
                <Skeleton height={10} width="70%" />
            </Stack>
        </Group>
    )
}

function Chats() {
    const [chats, setChats] = useState([])
    const [search, setSearch] = useState('')
    const [loading, setLoading] = useState(true)
    const navigate = useNavigate()

    const currentUserId = getCurrentUser()?.id

    useEffect(() => {
        apiFetch('/api/v1/chats')
            .then(response => response.json())
            .then(data => setChats(data.chats))
            .finally(() => setLoading(false))
    }, [])

    // subscribe to every chat in the list, and when a message arrives,
    // update that chat's last message
    const chatIds = chats.map(chat => chat.id).join(',')
    useEffect(() => {
        if (!chatIds) return
        const subscriptions = chatIds.split(',').map(chatId =>
            subscribeToChat(chatId, {
                received: (message) => setChats(prev => prev.map(chat =>
                    chat.id === message.chat_id ? { ...chat, last_message: message } : chat
                )),
            })
        )
        return () => subscriptions.forEach(subscription => subscription?.unsubscribe())
    }, [chatIds])

    const visibleChats = chats
        .filter(chat =>
            `${chat.other_user.first_name} ${chat.other_user.last_name}`.toLowerCase().includes(search.toLowerCase())
        )
        .sort((a, b) => lastActivity(b) - lastActivity(a))

    return (
        <PageShell size="md">
            <PageHeader
                eyebrow="Inbox"
                title="Your"
                highlight="chats"
                description="Pick up where you left off. New messages show up here live."
                right={
                    <Button
                        radius="xl"
                        variant="gradient"
                        gradient={{ from: 'teal', to: 'blue', deg: 60 }}
                        leftSection={<IconMessageCirclePlus size={18} />}
                        onClick={() => navigate('/users')}
                    >
                        New chat
                    </Button>
                }
            />

            <TextInput
                placeholder="Search chats..."
                leftSection={<IconSearch size={16} />}
                radius="xl"
                size="md"
                mb="md"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                styles={{ input: glassSurface }}
            />

            <SectionCard p="xs">
                {loading && [0, 1, 2].map(index => <ChatRowSkeleton key={index} />)}

                {visibleChats.map(chat => (
                    <ChatRow
                        key={chat.id}
                        chat={chat}
                        currentUserId={currentUserId}
                        onClick={() => navigate(`/chat/${chat.id}`)}
                    />
                ))}

                {!loading && visibleChats.length === 0 && (
                    <Stack align="center" gap="xs" py={48}>
                        <ThemeIcon size={56} radius="xl" variant="light" color="teal">
                            <IconMessages size={28} />
                        </ThemeIcon>
                        <Text fw={600} mt="xs">
                            {chats.length === 0 ? 'No chats yet' : 'No chats match your search'}
                        </Text>
                        {chats.length === 0 && (
                            <>
                                <Text c="dimmed" size="sm">
                                    Find someone and send the first message.
                                </Text>
                                <Button variant="light" radius="xl" mt="xs" onClick={() => navigate('/users')}>
                                    Find people
                                </Button>
                            </>
                        )}
                    </Stack>
                )}
            </SectionCard>
        </PageShell>
    )
}

export default Chats
