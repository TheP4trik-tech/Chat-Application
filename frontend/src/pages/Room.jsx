import { useEffect, useRef, useState } from "react";
import { Link, useParams } from "react-router";
import { Badge, Button, Center, Container, Group, Paper, Skeleton, Stack, Text, ThemeIcon } from "@mantine/core";
import { IconUsersGroup, IconWorld } from "@tabler/icons-react";
import { apiFetch } from "../api.js";
import { useInboxMessages } from "../action_cable/inbox.js";
import { getCurrentUser } from "../utils/currentUser.js";
import { glassSurface } from "../theme.js";
import { MessageComposer, MessageList } from "../components/Conversation.jsx";
import { withReceipt } from "../utils/messages.js";

function RoomHeader({ room }) {
    return (
        <Group
            justify="space-between"
            wrap="nowrap"
            px={{ base: 'sm', sm: 'lg' }}
            py="sm"
            style={{ ...glassSurface, borderBottom: '1px solid var(--mantine-color-default-border)' }}
        >
            <Group gap="sm" wrap="nowrap" style={{ minWidth: 0 }}>
                <ThemeIcon size={44} radius="xl" variant="gradient" gradient={{ from: 'teal', to: 'blue', deg: 60 }}>
                    <IconWorld size={24} />
                </ThemeIcon>
                {room ? (
                    <div style={{ minWidth: 0 }}>
                        <Text fw={700} truncate>
                            {room.main ? 'Main room' : room.name}
                        </Text>
                        <Text size="xs" c="dimmed" truncate>
                            Everyone can write here · only logged-in users can read
                        </Text>
                    </div>
                ) : (
                    <Stack gap={6}>
                        <Skeleton height={14} width={140} />
                        <Skeleton height={10} width={180} />
                    </Stack>
                )}
            </Group>
            <Badge visibleFrom="sm" variant="light" color="blue" radius="xl" leftSection={<IconUsersGroup size={12} />}>
                Public room
            </Badge>
        </Group>
    )
}

// /room → the main room, /room/:id → a specific room.
// `key` gives each room a fresh RoomView (same trick as Chat.jsx).
function Room() {
    const { id = 'main' } = useParams()
    return <RoomView key={id} id={id} />
}

function RoomView({ id }) {
    const [room, setRoom] = useState(null)
    const [notFound, setNotFound] = useState(false)
    const [messages, setMessages] = useState([])
    const [initialIds, setInitialIds] = useState(() => new Set())
    const [loading, setLoading] = useState(true)
    const [content, setContent] = useState('')
    const [sending, setSending] = useState(false)
    const textarea = useRef(null)

    const currentUserId = getCurrentUser()?.id

    // Your own message arrives twice (POST response + WebSocket echo); keep one
    // A message already shown (loaded from history, or your own after sending) only takes
    // the queued/delivered times it didn't have yet from the inbox copy
    const addMessage = (message) =>
        setMessages(prev => prev.some(existing => existing.id === message.id)
            ? prev.map(existing => existing.id === message.id ? withReceipt(existing, message) : existing)
            : [...prev, message])

    // "main" is only an alias: first resolve it to the real room, then load its messages
    useEffect(() => {
        apiFetch(`/api/v1/rooms/${id}`)
            .then(response => {
                if (response.status === 404) setNotFound(true)
                return response.ok ? response.json() : null
            })
            .then(data => {
                if (!data) return setLoading(false)
                setRoom(data.room)
                return apiFetch(`/api/v1/rooms/${data.room.id}/messages`)
                    .then(response => (response.ok ? response.json() : { messages: [] }))
                    .then(({ messages }) => {
                        setInitialIds(new Set(messages.map(message => message.id)))
                        setMessages(messages)
                    })
                    .finally(() => setLoading(false))
            })
    }, [id])

    // Live messages come through the user's inbox; keep the ones for this room
    useInboxMessages((message) => {
        if (room && message.room_id === room.id) addMessage(message)
    })

    const handleSend = async () => {
        const text = content.trim()
        if (!text || sending || !room) return

        setSending(true)
        try {
            const response = await apiFetch(`/api/v1/rooms/${room.id}/messages`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ content: text }),
            })
            if (response.ok) {
                const data = await response.json()
                addMessage(data.message)
                setContent('')
            }
        } finally {
            setSending(false)
            textarea.current?.focus()
        }
    }

    if (notFound) {
        return (
            <Center h="calc(100dvh - var(--app-top-h) - var(--app-bottom-h))">
                <Stack align="center" gap="sm">
                    <Text fw={600}>This room doesn't exist.</Text>
                    <Button component={Link} to="/room" variant="light" radius="xl">
                        Go to the main room
                    </Button>
                </Stack>
            </Center>
        )
    }

    return (
        <Container
            size="md"
            px={{ base: 0, sm: 'md' }}
            py={{ base: 0, sm: 'md' }}
            style={{ height: 'calc(100dvh - var(--app-top-h) - var(--app-bottom-h))' }}
        >
            <Paper withBorder className="chat-window" shadow="sm" style={{ height: '100%', display: 'flex', flexDirection: 'column', overflow: 'hidden' }}>
                <RoomHeader room={room} />

                <MessageList
                    messages={messages}
                    loading={loading}
                    initialIds={initialIds}
                    currentUserId={currentUserId}
                    showSenders
                    empty={
                        <Stack align="center" gap="xs" py={60}>
                            <ThemeIcon size={72} radius="xl" variant="gradient" gradient={{ from: 'teal', to: 'blue', deg: 60 }}>
                                <IconWorld size={38} />
                            </ThemeIcon>
                            <Text fw={700} size="lg" mt="xs">
                                Be the first to say hi 👋
                            </Text>
                            <Text c="dimmed" size="sm" ta="center" maw={300}>
                                Everyone who is logged in can read this room.
                            </Text>
                        </Stack>
                    }
                />

                <MessageComposer
                    value={content}
                    onChange={setContent}
                    onSend={handleSend}
                    sending={sending}
                    textareaRef={textarea}
                    placeholder="Message everyone..."
                />
            </Paper>
        </Container>
    )
}

export default Room
