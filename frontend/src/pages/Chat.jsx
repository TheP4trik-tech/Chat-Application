import { useEffect, useRef, useState } from "react";
import { Link, useParams } from "react-router";
import { ActionIcon, Badge, Button, Center, Container, Group, Paper, Skeleton, Stack, Text } from "@mantine/core";
import { IconArrowLeft, IconLockFilled } from "@tabler/icons-react";
import { apiFetch } from "../api.js";
import { useInboxMessages } from "../action_cable/inbox.js";
import { getCurrentUser } from "../utils/currentUser.js";
import { formatDate } from "../utils/time.js";
import { glassSurface } from "../theme.js";
import UserAvatar from "../components/UserAvatar.jsx";
import { MessageComposer, MessageList } from "../components/Conversation.jsx";
import { withReceipt } from "../utils/messages.js";

function ChatHeader({ chat }) {
    const otherUser = chat?.other_user
    return (
        <Group
            justify="space-between"
            wrap="nowrap"
            px={{ base: 'sm', sm: 'lg' }}
            py="sm"
            style={{ ...glassSurface, borderBottom: '1px solid var(--mantine-color-default-border)' }}
        >
            <Group gap="sm" wrap="nowrap" style={{ minWidth: 0 }}>
                <ActionIcon component={Link} to="/chats" variant="subtle" color="gray" radius="xl" size="lg" aria-label="Back to chats">
                    <IconArrowLeft size={20} />
                </ActionIcon>
                {otherUser ? (
                    <>
                        <UserAvatar user={otherUser} size={44} />
                        <div style={{ minWidth: 0 }}>
                            <Text fw={700} truncate>
                                {otherUser.first_name} {otherUser.last_name}
                            </Text>
                            <Text size="xs" c="dimmed" truncate>
                                Chatting since {formatDate(chat.created_at)}
                            </Text>
                        </div>
                    </>
                ) : (
                    <Group gap="sm">
                        <Skeleton circle height={44} />
                        <Stack gap={6}>
                            <Skeleton height={14} width={140} />
                            <Skeleton height={10} width={100} />
                        </Stack>
                    </Group>
                )}
            </Group>
            <Badge visibleFrom="sm" variant="light" color="teal" radius="xl" leftSection={<IconLockFilled size={12} />}>
                Just the two of you
            </Badge>
        </Group>
    )
}

// The route component: `key={id}` gives every chat a fresh ChatRoom, so going from
// /chat/1 to /chat/2 starts with clean state instead of resetting it by hand.
function Chat() {
    const { id } = useParams()
    return <ChatRoom key={id} id={id} />
}

function ChatRoom({ id }) {
    const [chat, setChat] = useState(null)
    const [notFound, setNotFound] = useState(false)
    const [messages, setMessages] = useState([])
    // ids of messages that were already there when the chat opened: those don't animate in
    const [initialIds, setInitialIds] = useState(() => new Set())
    const [loading, setLoading] = useState(true)
    const [content, setContent] = useState('')
    const [sending, setSending] = useState(false)
    const textarea = useRef(null)

    const currentUserId = getCurrentUser()?.id

    // Adds a message unless we already have it. Your own message arrives twice:
    // once from the POST response and once back over the WebSocket.
    // A message already shown (loaded from history, or your own after sending) only takes
    // the queued/delivered times it didn't have yet from the inbox copy
    const addMessage = (message) =>
        setMessages(prev => prev.some(existing => existing.id === message.id)
            ? prev.map(existing => existing.id === message.id ? withReceipt(existing, message) : existing)
            : [...prev, message])

    useEffect(() => {
        apiFetch(`/api/v1/chats/${id}`)
            .then(response => {
                if (response.status === 404) setNotFound(true)
                return response.ok ? response.json() : null
            })
            .then(data => setChat(data?.chat ?? null))

        apiFetch(`/api/v1/chats/${id}/messages`)
            .then(response => (response.ok ? response.json() : { messages: [] }))
            .then(data => {
                setInitialIds(new Set(data.messages.map(message => message.id)))
                setMessages(data.messages)
            })
            .finally(() => setLoading(false))
    }, [id])

    // Live messages come through the user's inbox; keep the ones for this chat
    useInboxMessages((message) => {
        if (String(message.chat_id) === String(id)) addMessage(message)
    })

    const handleSend = async () => {
        const text = content.trim()
        if (!text || sending) return

        setSending(true)
        try {
            const response = await apiFetch(`/api/v1/chats/${id}/messages`, {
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
                    <Text fw={600}>This chat doesn't exist (or isn't yours).</Text>
                    <Button component={Link} to="/chats" variant="light" radius="xl">
                        Back to chats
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
                <ChatHeader chat={chat} />

                <MessageList
                    messages={messages}
                    loading={loading}
                    initialIds={initialIds}
                    currentUserId={currentUserId}
                    empty={chat && (
                        <Stack align="center" gap="xs" py={60}>
                            <UserAvatar user={chat.other_user} size={72} />
                            <Text fw={700} size="lg" mt="xs">
                                Say hi to {chat.other_user.first_name} 👋
                            </Text>
                            <Text c="dimmed" size="sm" ta="center" maw={300}>
                                This is the very beginning of your conversation. Only the two of you can see it.
                            </Text>
                        </Stack>
                    )}
                />

                <MessageComposer
                    value={content}
                    onChange={setContent}
                    onSend={handleSend}
                    sending={sending}
                    textareaRef={textarea}
                    placeholder={chat ? `Message ${chat.other_user.first_name}...` : 'Type a message...'}
                />
            </Paper>
        </Container>
    )
}

export default Chat
