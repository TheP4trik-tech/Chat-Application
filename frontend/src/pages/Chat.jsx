import { useEffect, useRef, useState } from "react";
import { useParams } from "react-router";
import { ActionIcon, Box, Container, Paper, ScrollArea, Stack, Text, TextInput } from "@mantine/core";
import { IconSend } from "@tabler/icons-react";
import { apiFetch } from "../api.js";
import { subscribeToChat } from "../action_cable/chat_channel.js";

function Chat() {
    const { id } = useParams()
    const [messages, setMessages] = useState([])
    const [content, setContent] = useState('')
    const [sending, setSending] = useState(false)
    const viewport = useRef(null)

    const currentUserId = JSON.parse(localStorage.getItem('user') ?? 'null')?.id

    useEffect(() => {
        apiFetch(`/api/v1/chats/${id}/messages`)
            .then(response => response.json())
            .then(data => setMessages(data.messages))
    }, [id])

    useEffect(() => {
        const subscription = subscribeToChat(id, {
            received: (data) => setMessages(prev => [...prev, data])
        })

        return () => subscription?.unsubscribe()
    }, [id])

    useEffect(() => {
        viewport.current?.scrollTo({ top: viewport.current.scrollHeight, behavior: 'smooth' })
    }, [messages])

    const handleSend = async (e) => {
        e.preventDefault()
        if (!content.trim() || sending) return

        setSending(true)
        try {
            const response = await apiFetch(`/api/v1/chats/${id}/messages`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ content }),
            })
            if (response.ok) setContent('')
        } finally {
            setSending(false)
        }
    }

    return (
        <Container
            size="sm"
            px={0}
            style={{
                height: 'calc(100dvh - 70px)',
                display: 'flex',
                flexDirection: 'column',
            }}
        >
            <ScrollArea flex={1} px="md" py="sm" viewportRef={viewport}>
                <Stack gap="xs">
                    {messages.map((message) => {
                        const isMine = message.sender_id === currentUserId
                        return (
                            <Box key={message.id} style={{ display: 'flex', justifyContent: isMine ? 'flex-end' : 'flex-start' }}>
                                <Paper
                                    withBorder
                                    radius="lg"
                                    px="md"
                                    py="xs"
                                    maw="80%"
                                    style={{
                                        background: isMine
                                            ? 'linear-gradient(135deg, var(--mantine-color-teal-6), var(--mantine-color-blue-6))'
                                            : 'var(--mantine-color-default)',
                                        borderColor: 'var(--mantine-color-default-border)',
                                    }}
                                >
                                    <Text size="sm" c={isMine ? 'white' : undefined}>
                                        {message.content}
                                    </Text>
                                </Paper>
                            </Box>
                        )
                    })}
                </Stack>
            </ScrollArea>

            <Box px="md" py="sm" style={{ borderTop: '1px solid var(--mantine-color-default-border)' }}>
                <form onSubmit={handleSend}>
                    <TextInput
                        value={content}
                        onChange={(e) => setContent(e.target.value)}
                        placeholder="Type a message..."
                        radius="xl"
                        disabled={sending}
                        rightSection={
                            <ActionIcon type="submit" radius="xl" variant="gradient" gradient={{ from: 'teal', to: 'blue', deg: 60 }} disabled={sending || !content.trim()}>
                                <IconSend size={16} />
                            </ActionIcon>
                        }
                    />
                </form>
            </Box>
        </Container>
    )
}

export default Chat
