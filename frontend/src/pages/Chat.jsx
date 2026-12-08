import { useEffect, useRef, useState } from "react";
import { Link, useParams } from "react-router";
import { motion } from "framer-motion";
import { ActionIcon, Badge, Box, Button, Center, Container, Group, Paper, Progress, ScrollArea, Skeleton, Stack, Text, Textarea } from "@mantine/core";
import { IconArrowLeft, IconChecks, IconLockFilled, IconSend2 } from "@tabler/icons-react";
import { apiFetch } from "../api.js";
import { subscribeToChat } from "../action_cable/chat_channel.js";
import { getCurrentUser } from "../utils/currentUser.js";
import { formatDate, formatDayLabel, formatFullDate, formatMessageTime, isSameDay } from "../utils/time.js";
import { glassSurface } from "../theme.js";
import UserAvatar from "../components/UserAvatar.jsx";

// Must match the validation in app/models/message.rb
const MAX_LENGTH = 1000

// Messages from the same person within 2 minutes are drawn as one "group" (tighter spacing)
const GROUP_WINDOW_MS = 2 * 60 * 1000

function DaySeparator({ date }) {
    return (
        <Center my="sm">
            <Badge variant="default" radius="xl" size="sm" fw={600} tt="none" style={glassSurface}>
                {formatDayLabel(date)}
            </Badge>
        </Center>
    )
}

function MessageBubble({ message, isMine, grouped, animate }) {
    return (
        <motion.div
            initial={animate ? { opacity: 0, y: 10, scale: 0.97 } : false}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            transition={{ duration: 0.22, ease: 'easeOut' }}
            style={{
                display: 'flex',
                flexDirection: 'column',
                alignItems: isMine ? 'flex-end' : 'flex-start',
                marginTop: grouped ? 2 : 10,
            }}
        >
            <Box
                px="md"
                py={8}
                maw="min(75%, 520px)"
                style={{
                    // the corner pointing at the sender is less rounded, like a speech bubble tail
                    borderRadius: isMine ? '18px 18px 6px 18px' : '18px 18px 18px 6px',
                    background: isMine
                        ? 'linear-gradient(135deg, var(--mantine-color-teal-6), var(--mantine-color-blue-6))'
                        : 'light-dark(var(--mantine-color-white), var(--mantine-color-dark-5))',
                    border: isMine ? 'none' : '1px solid var(--mantine-color-default-border)',
                    boxShadow: isMine ? '0 4px 14px rgba(18, 184, 134, 0.22)' : '0 1px 2px rgba(0, 0, 0, 0.04)',
                }}
            >
                <Text size="sm" c={isMine ? 'white' : undefined} style={{ whiteSpace: 'pre-wrap', wordBreak: 'break-word' }}>
                    {message.content}
                </Text>
            </Box>
            <Group gap={3} mt={3} px={6} title={formatFullDate(message.created_at)}>
                <Text size="11px" c="dimmed">
                    {formatMessageTime(message.created_at)}
                </Text>
                {isMine && <IconChecks size={13} color="var(--mantine-color-teal-6)" />}
            </Group>
        </motion.div>
    )
}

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

function CharacterMeter({ length }) {
    const ratio = length / MAX_LENGTH
    const color = ratio >= 1 ? 'red' : ratio >= 0.8 ? 'orange' : 'teal'
    return (
        <Group gap="sm" wrap="nowrap" px={4} mb={8}>
            <Progress
                value={ratio * 100}
                size={5}
                radius="xl"
                color={color}
                transitionDuration={150}
                style={{ flex: 1 }}
                styles={color === 'teal' ? {
                    section: { background: 'linear-gradient(90deg, var(--mantine-color-teal-6), var(--mantine-color-blue-6))' },
                } : undefined}
                aria-label="Message length"
            />
            <Text size="11px" fw={600} c={ratio >= 1 ? 'red' : 'dimmed'} style={{ fontVariantNumeric: 'tabular-nums', flexShrink: 0 }}>
                {length} / {MAX_LENGTH}
            </Text>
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
    const viewport = useRef(null)
    const textarea = useRef(null)
    const hasScrolled = useRef(false)

    const currentUserId = getCurrentUser()?.id

    // Adds a message unless we already have it. Your own message arrives twice:
    // once from the POST response and once back over the WebSocket.
    const addMessage = (message) =>
        setMessages(prev => prev.some(existing => existing.id === message.id) ? prev : [...prev, message])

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

    useEffect(() => {
        const subscription = subscribeToChat(id, {
            received: (data) => addMessage(data)
        })

        return () => subscription?.unsubscribe()
    }, [id])

    // Jump to the bottom when the chat opens, scroll smoothly for new messages
    useEffect(() => {
        if (!viewport.current || messages.length === 0) return
        viewport.current.scrollTo({ top: viewport.current.scrollHeight, behavior: hasScrolled.current ? 'smooth' : 'auto' })
        hasScrolled.current = true
    }, [messages])

    const handleSend = async (e) => {
        e?.preventDefault()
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

    // Enter sends, Shift+Enter makes a new line
    const handleKeyDown = (e) => {
        if (e.key === 'Enter' && !e.shiftKey && !e.nativeEvent.isComposing) {
            e.preventDefault()
            handleSend()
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

                <ScrollArea
                    flex={1}
                    viewportRef={viewport}
                    style={{
                        // faint dotted "wallpaper" behind the messages
                        backgroundColor: 'light-dark(rgba(248, 250, 252, 0.85), rgba(20, 21, 24, 0.85))',
                        backgroundImage: 'radial-gradient(light-dark(rgba(18, 184, 134, 0.16), rgba(255, 255, 255, 0.06)) 1px, transparent 1px)',
                        backgroundSize: '18px 18px',
                    }}
                >
                    <Box px={{ base: 'sm', sm: 'lg' }} py="md">
                        {loading && (
                            <Stack gap="md">
                                <Skeleton height={36} width="45%" radius="xl" />
                                <Skeleton height={36} width="35%" radius="xl" ml="auto" />
                                <Skeleton height={36} width="55%" radius="xl" />
                            </Stack>
                        )}

                        {!loading && messages.length === 0 && chat && (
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

                        {messages.map((message, index) => {
                            const previous = messages[index - 1]
                            const newDay = !previous || !isSameDay(previous.created_at, message.created_at)
                            const grouped = !newDay
                                && previous.sender_id === message.sender_id
                                && new Date(message.created_at) - new Date(previous.created_at) < GROUP_WINDOW_MS
                            return (
                                <div key={message.id}>
                                    {newDay && <DaySeparator date={message.created_at} />}
                                    <MessageBubble
                                        message={message}
                                        isMine={message.sender_id === currentUserId}
                                        grouped={grouped}
                                        animate={!initialIds.has(message.id)}
                                    />
                                </div>
                            )
                        })}
                    </Box>
                </ScrollArea>

                <Box px={{ base: 'sm', sm: 'lg' }} pt="sm" pb="md" style={{ ...glassSurface, borderTop: '1px solid var(--mantine-color-default-border)' }}>
                    <CharacterMeter length={content.length} />
                    <form onSubmit={handleSend}>
                        <Group gap="sm" wrap="nowrap" align="flex-end">
                            <Textarea
                                ref={textarea}
                                value={content}
                                // maxLength stops typing/pasting past the limit; slice is a safety net
                                maxLength={MAX_LENGTH}
                                onChange={(e) => setContent(e.target.value.slice(0, MAX_LENGTH))}
                                onKeyDown={handleKeyDown}
                                placeholder={chat ? `Message ${chat.other_user.first_name}...` : 'Type a message...'}
                                radius="xl"
                                autosize
                                minRows={1}
                                maxRows={5}
                                style={{ flex: 1 }}
                                aria-label="Message"
                            />
                            <ActionIcon
                                type="submit"
                                size={42}
                                radius="xl"
                                variant="gradient"
                                gradient={{ from: 'teal', to: 'blue', deg: 60 }}
                                loading={sending}
                                disabled={!content.trim()}
                                aria-label="Send message"
                            >
                                <IconSend2 size={18} />
                            </ActionIcon>
                        </Group>
                    </form>
                </Box>
            </Paper>
        </Container>
    )
}

export default Chat
