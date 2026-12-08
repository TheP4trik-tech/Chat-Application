import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router'
import { Avatar, Box, Button, Container, Group, Paper, Stack, Text, TextInput, Title, UnstyledButton } from '@mantine/core'
import { IconMessageCirclePlus, IconSearch } from '@tabler/icons-react'
import { apiFetch } from '../api.js'
import { subscribeToChat } from '../action_cable/chat_channel.js'

// Chat formatting
function formatChatTime(dateString) {
    if (!dateString) return ''
    const date = new Date(dateString)
    const now = new Date()
    const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate())
    const dayDiff = Math.floor((startOfToday - new Date(date.getFullYear(), date.getMonth(), date.getDate())) / 86400000)

    if (dayDiff === 0) return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })
    if (dayDiff === 1) return 'Yesterday'
    if (dayDiff < 7) return date.toLocaleDateString([], { weekday: 'short' })
    return `${date.getDate()}. ${date.getMonth() + 1}. ${date.getFullYear()}`
}

function lastActivity(chat) {
    return new Date(chat.last_message?.created_at ?? chat.created_at)
}

function ChatRow({ chat, currentUserId, onClick }) {
    const { other_user: user, last_message: lastMessage } = chat
    const initials = `${user.first_name?.[0] ?? ''}${user.last_name?.[0] ?? ''}`

    const preview = lastMessage
        ? `${lastMessage.sender_id === currentUserId ? 'You: ' : ''}${lastMessage.content}`
        : 'No messages yet. Say hi!'

    return (
        <UnstyledButton
            onClick={onClick}
            px="md"
            py="sm"
            style={{ display: 'block', width: '100%', borderRadius: 'var(--mantine-radius-md)' }}
            className="chat-row"
        >
            <Group wrap="nowrap" gap="md">
                <Avatar size={52} radius="xl" variant="gradient" gradient={{ from: 'teal', to: 'blue', deg: 45 }}>
                    {initials}
                </Avatar>

                <Box style={{ flex: 1, minWidth: 0 }}>
                    <Group justify="space-between" wrap="nowrap" gap="xs">
                        <Text fw={600} truncate>
                            {user.first_name} {user.last_name}
                        </Text>
                        <Text size="xs" c="dimmed" style={{ flexShrink: 0 }}>
                            {formatChatTime(lastMessage?.created_at ?? chat.created_at)}
                        </Text>
                    </Group>
                    <Text size="sm" c="dimmed" truncate fs={lastMessage ? undefined : 'italic'}>
                        {preview}
                    </Text>
                </Box>
            </Group>
        </UnstyledButton>
    )
}

function Chats() {
    const [chats, setChats] = useState([])
    const [search, setSearch] = useState('')
    const [loading, setLoading] = useState(true)
    const navigate = useNavigate()

    const currentUserId = JSON.parse(localStorage.getItem('user') ?? 'null')?.id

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
        <Container size="sm" py={40}>
            <style>{`
                .chat-row { transition: background-color 120ms ease; }
                .chat-row:hover { background-color: light-dark(var(--mantine-color-gray-0), var(--mantine-color-dark-6)); }
            `}</style>

            <Stack gap="md">
                <Group justify="space-between">
                    <Title order={2}>Chats</Title>
                    <Button
                        radius="xl"
                        variant="light"
                        leftSection={<IconMessageCirclePlus size={16} />}
                        onClick={() => navigate('/users')}
                    >
                        New chat
                    </Button>
                </Group>

                <TextInput
                    placeholder="Search chats..."
                    leftSection={<IconSearch size={16} />}
                    radius="xl"
                    value={search}
                    onChange={(e) => setSearch(e.target.value)}
                />

                <Paper withBorder radius="lg" p="xs">
                    {visibleChats.map(chat => (
                        <ChatRow
                            key={chat.id}
                            chat={chat}
                            currentUserId={currentUserId}
                            onClick={() => navigate(`/chat/${chat.id}`)}
                        />
                    ))}

                    {!loading && visibleChats.length === 0 && (
                        <Stack align="center" gap="xs" py="xl">
                            <Text c="dimmed">
                                {chats.length === 0 ? 'No chats yet.' : 'No chats match your search.'}
                            </Text>
                            {chats.length === 0 && (
                                <Button variant="subtle" onClick={() => navigate('/users')}>
                                    Find someone to talk to
                                </Button>
                            )}
                        </Stack>
                    )}
                </Paper>
            </Stack>
        </Container>
    )
}

export default Chats
