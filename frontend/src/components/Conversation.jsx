import { useEffect, useRef } from "react";
import { motion } from "framer-motion";
import { ActionIcon, Badge, Box, Center, Group, Progress, ScrollArea, Skeleton, Stack, Text, Textarea } from "@mantine/core";
import { IconChecks, IconSend2 } from "@tabler/icons-react";
import { formatDayLabel, formatFullDate, formatMessageTime, formatReceiptTime, isSameDay } from "../utils/time.js";
import { glassSurface } from "../theme.js";
import UserAvatar from "./UserAvatar.jsx";

// Shared by the private chat page (Chat.jsx) and the room page (Room.jsx).

// Must match the validation in app/models/message.rb
export const MAX_LENGTH = 1000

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

// showSender: in a room, other people's messages start with their avatar + name
// (only on the first bubble of a group, like most chat apps)
function MessageBubble({ message, isMine, grouped, animate, showSender }) {
    const withSender = showSender && !isMine && !grouped && message.sender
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
                // keeps grouped room bubbles lined up under the first one's avatar
                paddingLeft: showSender && !isMine ? 36 : 0,
            }}
        >
            {withSender && (
                <Group gap={8} mb={4} ml={-36} wrap="nowrap">
                    <UserAvatar user={message.sender} size={28} />
                    <Text size="xs" fw={700} c="dimmed">
                        {message.sender.first_name} {message.sender.last_name}
                    </Text>
                </Group>
            )}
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
            <ReceiptTimes message={message} />
        </motion.div>
    )
}

// When the message entered RabbitMQ and when your inbox delivered it to you (your own
// receipt only), in your timezone. Missing for messages from before this existed.
function ReceiptTimes({ message }) {
    const parts = [
        message.queued_at && ['Queued', message.queued_at],
        message.delivered_at && ['Delivered', message.delivered_at],
    ].filter(Boolean)
    if (parts.length === 0) return null
    return (
        <Text size="10px" c="dimmed" px={6} lh={1.25}>
            {parts.map(([label, time], index) => (
                <span key={label} title={formatFullDate(time)}>
                    {index > 0 && ' · '}{label} {formatReceiptTime(time)}
                </span>
            ))}
        </Text>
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

// The scrolling message area: skeletons while loading, `empty` when there's nothing yet,
// day separators + grouped bubbles otherwise.
export function MessageList({ messages, loading, initialIds, currentUserId, empty, showSenders = false }) {
    const viewport = useRef(null)
    const hasScrolled = useRef(false)

    // Jump to the bottom when the conversation opens, scroll smoothly for new messages
    useEffect(() => {
        if (!viewport.current || messages.length === 0) return
        viewport.current.scrollTo({ top: viewport.current.scrollHeight, behavior: hasScrolled.current ? 'smooth' : 'auto' })
        hasScrolled.current = true
    }, [messages])

    return (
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

                {!loading && messages.length === 0 && empty}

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
                                showSender={showSenders}
                            />
                        </div>
                    )
                })}
            </Box>
        </ScrollArea>
    )
}

// Text box + send button. Enter sends, Shift+Enter makes a new line.
export function MessageComposer({ value, onChange, onSend, sending, placeholder, textareaRef }) {
    const handleKeyDown = (e) => {
        if (e.key === 'Enter' && !e.shiftKey && !e.nativeEvent.isComposing) {
            e.preventDefault()
            onSend()
        }
    }

    return (
        <Box px={{ base: 'sm', sm: 'lg' }} pt="sm" pb="md" style={{ ...glassSurface, borderTop: '1px solid var(--mantine-color-default-border)' }}>
            <CharacterMeter length={value.length} />
            <form onSubmit={(e) => { e.preventDefault(); onSend() }}>
                <Group gap="sm" wrap="nowrap" align="flex-end">
                    <Textarea
                        ref={textareaRef}
                        value={value}
                        // maxLength stops typing/pasting past the limit; slice is a safety net
                        maxLength={MAX_LENGTH}
                        onChange={(e) => onChange(e.target.value.slice(0, MAX_LENGTH))}
                        onKeyDown={handleKeyDown}
                        placeholder={placeholder}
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
                        disabled={!value.trim()}
                        aria-label="Send message"
                    >
                        <IconSend2 size={18} />
                    </ActionIcon>
                </Group>
            </form>
        </Box>
    )
}
